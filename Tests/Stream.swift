import AppKit
@main struct Replay {
    @MainActor static func main() async throws {
        let text = Script.extract(try String(contentsOfFile:CommandLine.arguments[1],encoding:.utf8))
        let layout = Layout(text,width:650,font:.systemFont(ofSize:38,weight:.semibold))
        var tracker = Follower(layout.tokens)
        let voice = Voice()
        var start = Date(), previous = -1
        voice.onReady = { start = Date() }
        voice.onWords = { phrase, segment in
            tracker.hear(phrase,start:segment)
            let i = layout.index(at:tracker.cursor)
            if i != previous {
                print(String(format:"%.2f",Date().timeIntervalSince(start)),i,layout.lines[i].text,phrase.suffix(10))
                fflush(stdout)
                previous = i
            }
        }
        voice.onError = { print("Error",$0) }
        try await voice.start(file: URL(fileURLWithPath:CommandLine.arguments[2]))
        voice.stop()
        print("End",previous,layout.lines.count)
    }
}
