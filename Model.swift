import SwiftUI
import UniformTypeIdentifiers
import IOKit.pwr_mgt

@MainActor final class CueModel: ObservableObject {
    @Published var title = "随声提词"
    @Published var script = ""
    @Published var files = Script.files
    @Published var layout = Layout("",width:640,font:.systemFont(ofSize:38))
    @Published var position = 0
    @Published var active = false
    @Published var preparing = false
    @Published var elapsed = 0
    @Published var level: Float = 0
    @Published var message: String?
    @Published var editor = false
    @Published var settings = false
    @Published var pinned = true { didSet { window?.level = pinned ? .floating : .normal } }
    @Published var compact = false
    @Published var fontSize = UserDefaults.standard.object(forKey:"font") as? Double ?? 38 {
        didSet { UserDefaults.standard.set(fontSize,forKey:"font"); reflow(width) }
    }
    @Published var speed = UserDefaults.standard.object(forKey:"speed") as? Double ?? 330 {
        didSet { UserDefaults.standard.set(speed,forKey:"speed") }
    }
    @Published var opacity = UserDefaults.standard.object(forKey:"opacity") as? Double ?? 0.98 {
        didSet { UserDefaults.standard.set(opacity,forKey:"opacity") }
    }
    @Published var follow = true { didSet { pause(); message = nil } }
    @Published var globalKey = false
    @Published var keyError = false
    let shortcut = Shortcut()
    func setKey(_ enabled: Bool) {
        shortcut.action = { [weak self] in
            guard let self, !self.editor, self.window?.isVisible == true, self.window?.isMiniaturized == false else { return }
            self.toggle()
        }
        if !enabled { shortcut.unregister() }
        globalKey = enabled && shortcut.register()
        keyError = enabled && !globalKey
        prefs.set(globalKey,forKey:"shortcut")
    }
    weak var window: NSWindow?
    var width: CGFloat = 752
    var font: NSFont { .systemFont(ofSize:fontSize,weight:.semibold) }
    var line: Int { layout.index(at:position) }
    var total: Int { layout.tokens.count }
    var finished: Bool { position >= total && total > 0 }
    var fraction: Double { Double(position) / Double(max(1,total)) }
    var running: Bool { active || preparing }
    var status: String {
        if preparing { return "正在准备麦克风…" }
        if finished { return "已读完" }
        if active { return follow ? "正在听" : "匀速播放" }
        if elapsed > 0 { return "已暂停" }
        return "\(total) 字 · 约 \(clock(Int(Double(total)*60/speed)))"
    }
    private var follower = Follower([])
    private var voice: Voice?
    private var startup: Task<Void,Never>?
    private var timer: Timer?
    private var lastTick: TimeInterval = 0, seconds = 0.0, autoPos = 0.0
    private var lastHeard: TimeInterval = 0
    private var power: IOPMAssertionID = 0
    private var originalSize: NSSize?
    private let prefs = UserDefaults.standard
    var draft: String { prefs.string(forKey:"draft") ?? "" }
    var draftTitle: String { prefs.string(forKey:"draftTitle") ?? "我的口播稿" }
    var incoming: [String:String] { prefs.dictionary(forKey:"incoming") as? [String:String] ?? [:] }
    func showIncoming() {
        guard let title = incoming["title"], let body = incoming["body"] else { return }
        replace(body,title:title)
        prefs.set(true,forKey:"showIncoming")
    }
    func receive(_ file: URL) -> String? {
        guard !editor && window?.attachedSheet == nil else { return "正在编辑文稿，请先完成编辑，再重新发送。" }
        guard !running else { return "提词器正在播放，请先暂停，再重新发送。" }
        guard ["md","txt","srt","vtt","markdown"].contains(file.pathExtension.lowercased()),
              let info = try? file.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey]),
              info.isRegularFile == true, let size = info.fileSize, size <= 1_000_000,
              let raw = try? String(contentsOf:file,encoding:.utf8) else {
            return "请发送 1 MB 以内的 UTF-8 文稿或字幕。"
        }
        let text = Script.extract(raw)
        guard text.contains(where:{ $0.isLetter || $0.isNumber }) else { return "没有找到可朗读的正文，已保留原稿。" }
        settings = false
        files = Script.files
        replace(text,title:Script.title(file))
        prefs.set(["title":title,"body":script],forKey:"incoming")
        prefs.set(true,forKey:"showIncoming")
        return nil
    }
    init() {
        if prefs.bool(forKey:"showIncoming") && incoming["body"] != nil { showIncoming() }
        else if prefs.bool(forKey:"useDraft") && !draft.isEmpty { replace(draft,title:draftTitle) }
        else if let url = files.first { load(url) }
        else if !draft.isEmpty { replace(draft,title:draftTitle) }
        else { replace("欢迎使用随声提词。\n点击上方的编辑按钮，粘贴你的口播稿。\n按空格开始，照着屏幕自然地读。\n停下来想一想，稿子也会等你。",title:"第一次使用") }
    }
    func clock(_ t: Int) -> String { String(format:"%02d:%02d",t/60,t%60) }
    func load(_ url: URL) {
        pause()
        do {
            let text = Script.extract(try String(contentsOf:url,encoding:.utf8))
            guard !Tokens.parse(text).isEmpty else { throw VoiceError("没有找到正文，可以直接粘贴稿件。") }
            replace(text,title:Script.title(url))
            prefs.set(false,forKey:"showIncoming")
            if files.contains(url) { prefs.set(false,forKey:"useDraft") }
            else { saveDraft() }
        } catch { message = "读取失败。请检查文件权限或粘贴纯文本。" }
    }
    func replace(_ raw: String, title name: String) {
        pause()
        let body = Script.extract(raw)
        guard !Tokens.parse(body).isEmpty else { message = "稿件中没有可以朗读的内容。"; return }
        title = name.isEmpty ? "我的口播稿" : name
        script = body
        position = 0; seconds = 0; elapsed = 0
        reflow(width)
        message = nil
    }
    func saveDraft() {
        prefs.set(false,forKey:"showIncoming")
        prefs.set(script,forKey:"draft")
        prefs.set(title,forKey:"draftTitle")
        prefs.set(true,forKey:"useDraft")
    }
    func chooseFile() {
        pause()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText,UTType(filenameExtension:"md")!,UTType(filenameExtension:"srt") ?? .text]
        panel.directoryURL = Script.folder
        panel.allowsMultipleSelection = false
        panel.level = .modalPanel
        if panel.runModal() == .OK, let file = panel.url { load(file) }
    }
    func reflow(_ new: CGFloat) {
        guard new > 140 else { return }
        width = new
        let next = Layout(script,width:new-92,font:font)
        position = min(position,next.tokens.count)
        if follower.script != next.tokens { follower = Follower(next.tokens,at:position) }
        layout = next
    }
    func toggleCompact() {
        guard let window else { return }
        let old = window.frame
        if !compact { originalSize = old.size }
        let size = compact ? (originalSize ?? NSSize(width:752,height:402)) : NSSize(width:old.width,height:max(226,fontSize*4.5+58))
        compact.toggle()
        window.minSize = NSSize(width:530,height:compact ? 195 : 296)
        window.setFrame(NSRect(x:old.midX-size.width/2,y:old.maxY-size.height,width:size.width,height:size.height),display:true)
    }
    func edit() { pause(); settings = false; editor = true }
    func go(_ idx: Int) {
        guard !layout.lines.isEmpty else { return }
        position = layout.lines[min(max(idx,0),layout.lines.count-1)].start
        autoPos = Double(position)
        follower.seek(position)
        lastHeard = ProcessInfo.processInfo.systemUptime
    }
    func restart() { pause(); go(0); elapsed = 0; seconds = 0; message = nil }
    func toggle() {
        if running { pause(); return }
        guard total > 0 else { edit(); return }
        if finished { restart() }
        settings = false; message = nil
        if !follow { begin(); return }
        preparing = true
        follower = Follower(layout.tokens,at:position)
        let mic = Voice()
        voice = mic
        mic.onReady = { [weak self] in self?.begin() }
        mic.onLevel = { [weak self] volume in self?.level = volume }
        mic.onError = { [weak self] reason in self?.fail(reason) }
        mic.onWords = { [weak self] phrase,start in
            guard let self, self.active else { return }
            self.follower.hear(phrase,start:start)
            if self.position != self.follower.cursor {
                self.position = self.follower.cursor
                self.lastHeard = ProcessInfo.processInfo.systemUptime
                if self.finished { self.pause() }
            }
        }
        startup = Task { [weak self] in
            do { try await mic.start() }
            catch { if !mic.stopped { self?.fail(error.localizedDescription) } }
        }
    }
    func fail(_ reason: String) { pause(); message = reason }
    private func begin() {
        active = true; preparing = false
        autoPos = Double(position)
        lastTick = ProcessInfo.processInfo.systemUptime
        lastHeard = lastTick
        IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,IOPMAssertionLevel(kIOPMAssertionLevelOn),"随声提词" as CFString,&power)
        let task = Timer(timeInterval:0.06,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer = task; RunLoop.main.add(task,forMode:.common)
    }
    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(0.3,now-lastTick)
        lastTick = now
        seconds += dt
        if elapsed != Int(seconds) { elapsed = Int(seconds) }
        if follow {
            if now-lastHeard > 9 && level > 0.14 && message == nil { message = "暂未对上稿件，点一下正在读的那行即可继续。" }
            if now-lastHeard < 1 && message != nil { message = nil }
        } else {
            autoPos += dt * speed/60
            if position != Int(autoPos) { position = min(total,Int(autoPos)) }
            if finished { pause() }
        }
    }
    func pause() {
        startup?.cancel(); startup = nil
        voice?.stop(); voice = nil
        timer?.invalidate(); timer = nil
        active = false; preparing = false; level = 0
        if power != 0 { IOPMAssertionRelease(power); power = 0 }
    }
}
