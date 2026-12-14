import AppKit

@main struct ReceiveTests {
    @MainActor static func main() throws {
        // Run as a separate CLI binary so the installed app's preferences stay untouched.
        precondition(Bundle.main.bundleIdentifier != "local.koubo.SuiShengCue")
        // Start from empty draft slots so earlier runs cannot affect the result.
        let keys = ["draft","draftTitle","useDraft","incoming","showIncoming"]
        keys.forEach(UserDefaults.standard.removeObject(forKey:))
        defer { keys.forEach(UserDefaults.standard.removeObject(forKey:)) }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:dir) }
        let file = dir.appendingPathComponent("收到的稿.srt")
        try "1\n00:00:00,000 --> 00:00:01,200\n500\n\n2\n00:00:01,200 --> 00:00:02,000\n条视频".write(to:file,atomically:true,encoding:.utf8)
        let m = CueModel()
        m.replace("手动草稿",title:"保留")
        m.saveDraft()
        m.editor = true
        precondition(m.receive(file) != nil && m.script == "手动草稿")
        m.editor = false
        m.active = true
        precondition(m.receive(file) != nil && m.active && m.script == "手动草稿")
        m.active = false
        precondition(m.receive(file) == nil && m.script == "500\n条视频" && m.draft == "手动草稿")
        precondition(!m.running && m.position == 0)
        try "# 空稿".write(to:file,atomically:true,encoding:.utf8)
        precondition(m.receive(file) != nil && m.script == "500\n条视频")
        let reopened = CueModel()
        precondition(reopened.script == m.script && reopened.title == "收到的稿" && reopened.draft == "手动草稿")
        print("通过：编辑与播放保护、数字字幕、草稿隔离、空稿保留、恢复来稿")
    }
}
