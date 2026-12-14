import SwiftUI

@main @MainActor final class Launcher: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow!
    private var model: CueModel!
    private var keys: Any?
    private var pendingFile: URL?
    func application(_ application: NSApplication, openFiles filenames: [String]) {
        guard filenames.count == 1, let path = filenames.first else {
            application.reply(toOpenOrPrint:.failure)
            return
        }
        let url = URL(fileURLWithPath:path)
        if window == nil { pendingFile = url }
        else { receive(url) }
        application.reply(toOpenOrPrint:.success)
    }
    private func receive(_ file: URL) {
        let error = model.receive(file)
        if let error { model.message = error }
        if !model.running && !model.editor {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps:true)
        }
        // Only acknowledge the specific send request after parsing and updating the model.
        let id = file.deletingLastPathComponent().lastPathComponent
        if id.hasPrefix("suisheng-") {
            let receipt: [String:Any] = ["id":id,"error":error ?? "","title":model.title,
                                       "units":model.total,"lines":model.script.split(separator:"\n").count]
            UserDefaults.standard.set(receipt, forKey:"cueReceipt")
        }
    }
    static func main() {
        let app = NSApplication.shared
        let delegate = Launcher()
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        model = CueModel()
        NSApp.appearance = NSAppearance(named:.darkAqua)
        menu()
        let area = NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1280,height:800)
        let rect = NSRect(x:area.midX-376,y:area.maxY-412,width:752,height:402)
        window = NSWindow(contentRect:rect,styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.title = "随声提词"
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        window.minSize = NSSize(width:530,height:296)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        window.delegate = self
        model.window = window
        if UserDefaults.standard.bool(forKey:"shortcut") { model.setKey(true) }
        let host = NSHostingView(rootView:CueView(m:model).ignoresSafeArea())
        host.sizingOptions = []
        window.contentView = host
        window.setFrame(rect,display:true)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        keys = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            guard let self, self.window.isKeyWindow, self.window.attachedSheet == nil,
                  !self.model.editor, !self.model.settings,
                  e.modifierFlags.intersection([.command,.control,.option]).isEmpty else { return e }
            let m = self.model!
            switch e.keyCode {
            case 49: if !e.isARepeat { m.toggle() }
            case 126: m.go(m.line - 1)
            case 125: m.go(m.line + 1)
            case 53: if m.running { m.pause() } else if m.compact { m.toggleCompact() }
            case 115: m.restart()
            default:return e
            }
            return nil
        }
        if let file = pendingFile { pendingFile = nil; receive(file) }
        #if TEST_UI
        runUI(model, window)
        #endif
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func windowWillClose(_ notification: Notification) { model.pause() }
    func windowWillMiniaturize(_ notification: Notification) { model.pause() }
    func applicationWillTerminate(_ notification: Notification) { model.pause(); model.shortcut.unregister() }
    func applicationDidHide(_ notification: Notification) { model.pause() }
    func menu() {
        let bar = NSMenu()
        func add(_ name: String, _ items: [(String,Selector,String)]) {
            let sub = NSMenu(title:name)
            let parent = NSMenuItem()
            bar.addItem(parent)
            parent.submenu = sub
            for (label,sel,key) in items { sub.addItem(withTitle:label,action:sel,keyEquivalent:key) }
        }
        add("随声提词",[("隐藏随声提词",#selector(NSApplication.hide(_:)),"h"),("退出随声提词",#selector(NSApplication.terminate(_:)),"q")])
        add("文稿",[("打开文稿…",#selector(openScript),"o"),("粘贴或编辑…",#selector(editScript),"e"),("关闭窗口",#selector(NSWindow.performClose(_:)),"w")])
        add("编辑",[("撤销",Selector(("undo:")),"z"),("重做",Selector(("redo:")),"Z"),("剪切",#selector(NSText.cut(_:)),"x"),("复制",#selector(NSText.copy(_:)),"c"),("粘贴",#selector(NSText.paste(_:)),"v"),("全选",#selector(NSText.selectAll(_:)),"a")])
        add("提词",[("回到开头",#selector(reset),"r"),("切换精简窗口",#selector(compact),"k"),("放大文字",#selector(bigger),"="),("缩小文字",#selector(smaller),"-")])
        NSApp.mainMenu = bar
    }
    @objc func openScript() { if !model.editor { model.chooseFile() } }
    @objc func editScript() { if !model.editor { model.edit() } }
    @objc func reset() { if !model.editor { model.restart() } }
    @objc func compact() { if !model.editor { model.toggleCompact() } }
    @objc func bigger() { model.fontSize = min(58,model.fontSize+2) }
    @objc func smaller() { model.fontSize = max(24,model.fontSize-2) }
}
