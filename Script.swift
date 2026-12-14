import AppKit

enum Script {
    static var folder: URL {
        let base = Bundle.main.bundleURL.deletingLastPathComponent()
        let local = base.appendingPathComponent("选题")
        if FileManager.default.fileExists(atPath: local.path) { return local }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents/口播/选题")
    }
    static var files: [URL] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return urls.filter { $0.lastPathComponent.contains("口播稿") && ["md","txt"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
    static func title(_ file: URL) -> String {
        file.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: #"^\d{4}-\d{2}-\d{2}-|[-_ ]?口播稿$"#, with: "", options: .regularExpression)
    }
    static func extract(_ source: String) -> String {
        let lines = source.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of: "\u{feff}", with: "").components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let start = lines.firstIndex { $0.hasPrefix("#") && $0.contains("提词器") }
            ?? lines.firstIndex { $0.hasPrefix("##") && $0.contains("口播稿") }
        let timing = try! NSRegularExpression(pattern: #"^(?:[0-9]+:)?[0-9]{2}:[0-9]{2}[.,][0-9]+\s*-->\s*(?:[0-9]+:)?[0-9]{2}:[0-9]{2}[.,][0-9]+"#)
        let timestamps = lines.map { timing.firstMatch(in:$0,range:NSRange($0.startIndex..., in:$0)) != nil }
        if timestamps.contains(true) {
            var cues = [String]()
            var reading = false
            for (index,line) in lines.enumerated() {
                if timestamps[index] { reading = true; continue }
                if line.isEmpty { reading = false; continue }
                if !reading || (index+1 < lines.count && timestamps[index+1] && Int(line) != nil) { continue }
                let plain = line.replacingOccurrences(of:#"<[^>]+>"#,with:"",options:.regularExpression)
                if !plain.isEmpty { cues.append(plain) }
            }
            return cues.joined(separator:"\n")
        }
        var result = [String]()
        for line in lines.dropFirst(start.map { $0 + 1 } ?? 0) {
            if start != nil && (line.hasPrefix("#") || line.hasPrefix("**可删") || line.hasPrefix("**备注") || line.hasPrefix("**想剪成")) { break }
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix(">") || line.hasPrefix("|") || line.hasPrefix("![") || line == "---" { continue }
            let clean = line.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]+\)"#, with: "$1", options: .regularExpression)
                .replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
            result.append(clean)
        }
        return result.joined(separator: "\n")
    }
}

struct CueLine {
    let text: String
    let start: Int
    let end: Int
    let cuts: [Int] // UTF-16 offsets after each spoken unit
}

// Use one coordinate system for recognition, layout changes and manual seeking.
enum Tokens {
    private static var readings = [Character:String]()
    private static let numbers: NumberFormatter = {
        let n = NumberFormatter()
        n.locale = Locale(identifier:"zh_CN")
        n.numberStyle = .spellOut
        return n
    }()
    static func reading(_ c: Character) -> String {
        if let cached = readings[c] { return cached }
        let s = String(c)
        let code = c.isASCII ? s.lowercased() : (s.applyingTransform(.mandarinToLatin, reverse:false)?
            .folding(options: [.diacriticInsensitive,.caseInsensitive], locale: nil) ?? s)
        readings[c] = code
        return code
    }
    static func scan(_ text: String, append: (String,Int)->Void) {
        var digits = ""
        var offset = 0
        func flush() {
            guard !digits.isEmpty else { return }
            let value: String
            if digits.count <= 8, let n = Int(digits), !digits.hasPrefix("0") {
                value = numbers.string(from: NSNumber(value:n)) ?? digits
            } else { value = digits.map { String(Array("零一二三四五六七八九")[$0.wholeNumberValue ?? 0]) }.joined() }
            for c in value { append(reading(c), offset) }
            digits = ""
        }
        for c in text {
            if c.isASCII && c.isNumber { digits.append(c) }
            else {
                flush()
                if c.isLetter || c.isNumber { append(reading(c),offset + c.utf16.count) }
            }
            offset += c.utf16.count
        }
        flush()
    }
    static func parse(_ text: String) -> [String] {
        var values = [String]()
        scan(text) { key,_ in values.append(key) }
        return values
    }
}

struct Layout {
    var lines = [CueLine]()
    var tokens = [String]()
    init(_ text: String, width: CGFloat, font: NSFont) {
        // Prefer breathing points. Avoid orphan punctuation, short tails and split Latin words.
        let stops = "，。！？；：、,.!?;: ”」）》"
        let closing = "，。！？；：、,.!?;:”」）》%％"
        var widths = [Character:CGFloat]()
        for paragraph in text.split(whereSeparator: \.isNewline) {
            let chars = Array(paragraph)
            var start = 0
            while start < chars.count {
                var i = start, w = CGFloat(0), best = start, cost = CGFloat.infinity
                while i < chars.count {
                    let c = chars[i]
                    if widths[c] == nil { widths[c] = (String(c) as NSString).size(withAttributes:[.font:font]).width }
                    w += widths[c]!
                    if w > width && i > start { break }
                    i += 1
                    if i == chars.count { best = i; break }
                    if closing.contains(chars[i]) || "“「（《".contains(c) { continue }
                    let wordBreak = (c.isASCII && chars[i].isASCII && !stops.contains(c))
                    let penalty = (width - w) / font.pointSize + ("，。！？；：、,.!?;:".contains(c) ? 0 : c == " " ? 5 : 10)
                        + (wordBreak ? 12 : 0) + (chars.count - i < 4 ? 5 : 0)
                    if penalty < cost { cost = penalty; best = i }
                }
                if best == start { best = max(start + 1,i) }
                let slice = String(chars[start..<best]).trimmingCharacters(in:.whitespaces)
                let begin = tokens.count
                var cuts = [Int]()
                Tokens.scan(slice) { key,cut in tokens.append(key); cuts.append(cut) }
                if !cuts.isEmpty { lines.append(CueLine(text:slice,start:begin,end:tokens.count,cuts:cuts)) }
                start = best
            }
        }
    }
    func index(at cursor: Int) -> Int {
        lines.firstIndex { cursor < $0.end } ?? max(0,lines.count - 1)
    }
}

struct Follower {
    var script: [String]
    var cursor = 0
    private var previous = [String]()
    private var segment: Double = -1
    private var ignored = 0
    init(_ script: [String], at position: Int = 0) {
        self.script = script
        cursor = position
    }
    mutating func seek(_ to: Int) {
        cursor = max(0, min(script.count,to))
        ignored = previous.count
    }
    mutating func hear(_ words: String, start: Double) {
        if start != segment { segment = start; ignored = 0; previous = [] }
        let full = Tokens.parse(words)
        guard full != previous else { return }
        previous = full
        let heard = Array(full.dropFirst(ignored).suffix(18))
        guard heard.count >= 2 else { return }
        let lo = max(0,cursor - 48), hi = min(script.count,cursor + 82)
        // Suffix alignment with local restarts. An exact ending anchors the cursor.
        var last = [Int](repeating:0,count:hi - lo + 1)
        var best = 0, target = cursor
        for (k,sound) in heard.enumerated() {
            var row = [Int](repeating:0,count:last.count)
            for j in 1..<last.count {
                let hit = script[lo + j - 1] == sound
                row[j] = max(0,last[j-1] + (hit ? 4 : -3),row[j-1] - 4,last[j] - 4)
                guard hit && k == heard.count - 1 else { continue }
                let delta = lo + j - cursor
                if delta > 4 {
                    let anchor = delta > 12 ? 4 : 2
                    guard heard.count >= anchor, lo+j >= anchor,
                          script[(lo+j-anchor)..<(lo+j)].elementsEqual(heard.suffix(anchor)) else { continue }
                }
                let adjusted = row[j] - min(12,abs(delta - 1)/3)
                if adjusted > best { best = adjusted; target = lo + j }
            }
            last = row
        }
        let delta = target - cursor
        if delta > 0 && best >= (delta <= 4 ? 7 : delta <= 12 ? 9 : 12) {
            cursor = target
        } else if delta < -5 && best >= 15 && heard.count >= 5 &&
                    target >= 5 && script[(target-5)..<target].elementsEqual(heard.suffix(5)) {
            // A clear repeat may move back. A single revised syllable never can.
            cursor = target
        }
    }
}
