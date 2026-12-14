import AppKit
@MainActor func runUI(_ m: CueModel,_ window:NSWindow) {
    Task { @MainActor in
        let folder = URL(fileURLWithPath:ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] ?? NSTemporaryDirectory())
        @MainActor func snap(_ name:String) {
            let v = window.contentView!
            let b = v.bitmapImageRepForCachingDisplay(in:v.bounds)!
            v.cacheDisplay(in:v.bounds,to:b)
            try! b.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name+".png"))
        }
        try! await Task.sleep(for:.milliseconds(600))
        snap("main")
        m.setKey(true); print("Shortcut registered",m.globalKey); m.setKey(false)
        @MainActor func click(_ x: Double, _ y: Double) {
            for type: NSEvent.EventType in [.leftMouseDown,.leftMouseUp] {
                let event = NSEvent.mouseEvent(with:type,location:NSPoint(x:x,y:window.frame.height-y),modifierFlags:[],timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:window.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
                NSApp.postEvent(event,atStart:false)
            }
        }
        click(652,22)
        try! await Task.sleep(for:.milliseconds(220))
        precondition(!m.pinned)
        click(618,22)
        try! await Task.sleep(for:.milliseconds(440))
        precondition(m.editor)
        m.editor = false
        try! await Task.sleep(for:.milliseconds(480))
        m.follow = false
        click(376,369)
        try! await Task.sleep(for:.seconds(3.6))
        print("AUTO",m.active,m.position); precondition(m.active && m.position > 10)
        m.pause()
        snap("auto")
        m.toggleCompact()
        try! await Task.sleep(for:.milliseconds(400))
        snap("compact")
        m.toggleCompact()
        m.restart()
        precondition(m.position == 0 && !m.active && !m.compact)
        window.setFrame(NSRect(x:300,y:400,width:530,height:296),display:true)
        try! await Task.sleep(for:.milliseconds(400))
        snap("narrow")
        // Pose the listening state for the README screenshot. The microphone stays off.
        window.setFrame(NSRect(x:300,y:400,width:752,height:402),display:true)
        m.follow = true
        m.pinned = true
        try! await Task.sleep(for:.milliseconds(400))
        let index = m.layout.lines.firstIndex { $0.text.hasPrefix("停下来") } ?? min(3,m.layout.lines.count-1)
        m.go(index)
        m.position = m.layout.lines[index].start + min(6,m.layout.lines[index].cuts.count)
        m.elapsed = 12
        m.level = 0.5
        m.active = true
        try! await Task.sleep(for:.milliseconds(600))
        snap("preview")
        m.pause()
        NSApp.terminate(nil)
    }
}
