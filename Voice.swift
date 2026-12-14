import AVFoundation
import Speech
import Accelerate

struct VoiceError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
    init(_ message: String) { self.message = message }
}

// The microphone tap owns the converter. Only independent PCM buffers leave the tap.
final class InputBridge: @unchecked Sendable {
    let converter: AVAudioConverter
    let output: AsyncStream<AnalyzerInput>.Continuation
    let volume: @Sendable (Float) -> Void
    private var samples = 0
    init(from input: AVAudioFormat, to format: AVAudioFormat,
         output: AsyncStream<AnalyzerInput>.Continuation,
         volume: @escaping @Sendable (Float) -> Void) throws {
        guard let converter = AVAudioConverter(from:input,to:format) else { throw VoiceError("麦克风格式不可用，请更换系统输入设备。") }
        self.converter = converter
        self.output = output
        self.volume = volume
    }
    func send(_ audio: AVAudioPCMBuffer) {
        let format = converter.outputFormat
        let frames = ceil(Double(audio.frameLength) * format.sampleRate / audio.format.sampleRate) + 32
        guard let copy = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(frames)) else { return }
        var consumed = false
        var error: NSError?
        let status = converter.convert(to:copy,error:&error) { _,state in
            if consumed { state.pointee = .noDataNow; return nil }
            consumed = true
            state.pointee = .haveData
            return audio
        }
        guard status != .error, copy.frameLength > 0 else {
            if error != nil { output.finish() }
            return
        }
        samples += Int(audio.frameLength)
        if samples >= Int(audio.format.sampleRate / 10), let data = audio.floatChannelData?[0] {
            samples = 0
            var rms: Float = 0
            vDSP_rmsqv(data,1,&rms,vDSP_Length(audio.frameLength))
            volume(min(1,sqrt(rms)*3))
        }
        output.yield(AnalyzerInput(buffer:copy))
    }
}

@MainActor final class Voice {
    private var engine: AVAudioEngine?
    private var analyzer: SpeechAnalyzer?
    private var pipe: AsyncStream<AnalyzerInput>.Continuation?
    private var reader: Task<Void,Never>?
    private var change: NSObjectProtocol?
    var onWords: ((String,Double)->Void)?
    var onLevel: ((Float)->Void)?
    var onError: ((String)->Void)?
    var onReady: (()->Void)?
    var stopped = false

    func start(file: URL? = nil) async throws {
        if file == nil {
            guard await AVCaptureDevice.requestAccess(for:.audio) else {
                throw VoiceError("请在「系统设置 → 隐私与安全性 → 麦克风」允许随声提词，或切换到匀速。")
            }
        }
        try Task.checkCancellation()
        guard !stopped else { return }
        let locale = Locale(identifier:"zh_CN")
        let module = DictationTranscriber(locale:locale,preset:.progressiveLongDictation)
        guard await DictationTranscriber.installedLocales.contains(where:{$0.identifier.replacingOccurrences(of:"-",with:"_") == "zh_CN"}),
              let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith:[module]) else {
            throw VoiceError("请在系统键盘设置中添加普通话听写，或切换到匀速。")
        }
        guard !stopped else { return }
        let analyzer = SpeechAnalyzer(modules:[module])
        self.analyzer = analyzer
        let (stream,out) = AsyncStream<AnalyzerInput>.makeStream(bufferingPolicy:.bufferingNewest(180))
        pipe = out
        reader = Task { [weak self] in
            do {
                for try await result in module.results {
                    guard self?.stopped == false else { return }
                    self?.onWords?(String(result.text.characters),result.range.start.seconds)
                }
                if file == nil && self?.stopped == false { self?.onError?("听写已中断，请重新开始。") }
            } catch {
                if self?.stopped == false { self?.onError?("听写中断，点击重试或切换到匀速。") }
            }
        }
        try await analyzer.start(inputSequence:stream)
        guard !stopped else { return }
        if let file {
            let source = try AVAudioFile(forReading:file)
            let bridge = try InputBridge(from:source.processingFormat,to:format,output:out,volume:{_ in})
            let size = AVAudioFrameCount(source.processingFormat.sampleRate * 0.05)
            let block = AVAudioPCMBuffer(pcmFormat:source.processingFormat,frameCapacity:size)!
            let start = ContinuousClock.now
            onReady?()
            while source.framePosition < source.length && !stopped {
                try source.read(into:block,frameCount:size)
                bridge.send(block)
                try await Task.sleep(until:start.advanced(by:.seconds(Double(source.framePosition)/source.processingFormat.sampleRate)),clock:.continuous)
            }
            out.finish()
            if !stopped { try await analyzer.finalizeAndFinishThroughEndOfInput(); await reader?.value }
            return
        }
        guard AVCaptureDevice.default(for:.audio) != nil else { throw VoiceError("没有找到麦克风，请检查系统声音输入。") }
        let engine = AVAudioEngine()
        let node = engine.inputNode
        let input = node.outputFormat(forBus:0)
        guard input.sampleRate > 0, input.channelCount > 0 else { throw VoiceError("麦克风暂时不可用，请检查系统声音输入。") }
        let bridge = try InputBridge(from:input,to:format,output:out) { [weak self] level in
            Task { @MainActor in self?.onLevel?(level) }
        }
        self.engine = engine
        node.installTap(onBus:0,bufferSize:2048,format:input) { buffer,_ in bridge.send(buffer) }
        engine.prepare()
        try engine.start()
        change = NotificationCenter.default.addObserver(forName:.AVAudioEngineConfigurationChange, object:engine,queue:.main) { [weak self] _ in
            Task { @MainActor in self?.onError?("输入设备已变化，请重新开始。") }
        }
        onReady?()
    }
    func stop() {
        stopped = true
        if let change { NotificationCenter.default.removeObserver(change) }
        engine?.stop()
        engine?.inputNode.removeTap(onBus:0)
        engine = nil
        pipe?.finish()
        reader?.cancel()
        if let analyzer { Task { await analyzer.cancelAndFinishNow() } }
        onWords = nil; onError = nil; onLevel = nil; onReady = nil
    }
}
