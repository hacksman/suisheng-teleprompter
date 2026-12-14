import SwiftUI

struct Tool: View {
    let icon: String
    let hint: String
    var selected = false
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:15,weight:.medium))
                .foregroundStyle(selected ? mint : .white.opacity(hover ? 1 : 0.76))
                .frame(width:30,height:30)
                .background(.white.opacity(hover ? 0.11 : 0),in:RoundedRectangle(cornerRadius:8))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hover = $0 }.help(hint).accessibilityLabel(hint)
    }
}

struct DragArea: NSViewRepresentable {
    class Handle: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with:event) }
    }
    func makeNSView(context:Context) -> Handle { Handle() }
    func updateNSView(_ v:Handle,context:Context) {}
}

struct Header: View {
    @ObservedObject var m: CueModel
    var body: some View {
        HStack(spacing:6) {
            Menu {
                Button("打开文稿…",systemImage:"folder") { m.chooseFile() }
                Button("粘贴或编辑…",systemImage:"square.and.pencil") { m.edit() }
                if let title = m.incoming["title"] { Button("最近收到 · " + title) { m.showIncoming() } }
                if !m.draft.isEmpty { Button("草稿 · " + m.draftTitle) { m.replace(m.draft,title:m.draftTitle); m.saveDraft() } }
                Divider()
                ForEach(m.files,id:\.self) { file in
                    Button(file.deletingPathExtension().lastPathComponent) { m.load(file) }
                }
                Button("刷新「选题」目录",systemImage:"arrow.clockwise") { m.files = Script.files }
            } label: {
                HStack(spacing:7) {
                    Image(systemName:"doc.text").foregroundStyle(dim)
                    Text(m.title).lineLimit(1).fontWeight(.medium)
                    
                }.foregroundStyle(.white.opacity(0.88))
            }.menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize(horizontal:false,vertical:true)
                .frame(maxWidth:215,alignment:.leading).help("切换稿件或打开文件 ⌘O")
            DragArea().frame(minWidth:20,maxWidth:.infinity)
            if m.compact {
                Tool(icon:m.running ? "pause.fill" : "play.fill",hint:"开始或暂停 · 空格",selected:true) { m.toggle() }
            }
            Tool(icon:"square.and.pencil",hint:"粘贴或编辑文稿 ⌘E") { m.edit() }
            Tool(icon:m.pinned ? "pin.fill":"pin",hint:m.pinned ? "取消置顶":"置顶显示",selected:m.pinned) { m.pinned.toggle() }
            Tool(icon:m.compact ? "arrow.up.left.and.arrow.down.right":"arrow.down.right.and.arrow.up.left",hint:"切换精简窗口 ⌘K",selected:m.compact) { m.toggleCompact() }
            Tool(icon:"slider.horizontal.3",hint:"字号、语速和透明度") { m.settings.toggle() }
                .popover(isPresented:$m.settings,arrowEdge:.bottom) { Options(m:m) }
        }.padding(.leading,86).padding(.trailing,13).frame(height:44)
    }
}

struct Options: View {
    @ObservedObject var m: CueModel
    var body: some View {
        VStack(alignment:.leading,spacing:17) {
            HStack { Text("提词设置").font(.headline); Spacer(); Button("完成") { m.settings = false }.buttonStyle(.plain).foregroundStyle(mint) }
            Picker("",selection:$m.follow) {
                Text("语音跟随").tag(true)
                Text("匀速播放").tag(false)
            }.labelsHidden().pickerStyle(.segmented)
            HStack { Text("字号"); Slider(value:$m.fontSize,in:24...58,step:2); Text("\(Int(m.fontSize))").frame(width:51,alignment:.trailing) }
            HStack { Text("语速"); Slider(value:$m.speed,in:90...510,step:15); Text("\(Int(m.speed)) 字/分").frame(width:74,alignment:.trailing) }.disabled(m.follow).opacity(m.follow ? 0.45:1)
            HStack { Text("底色"); Slider(value:$m.opacity,in:0.45...1,step:0.05); Text("\(Int((m.opacity*100).rounded()))%").frame(width:51,alignment:.trailing) }
            Divider()
            Toggle("跨应用播放 / 暂停   ⌃⇧空格",isOn:Binding(get:{m.globalKey},set:{ m.setKey($0) })).toggleStyle(.checkbox)
            if m.keyError { Text("快捷键被占用，请在提词窗口内按空格。").foregroundStyle(.orange).font(.caption) }
            Text("空格  播放或暂停      ↑ ↓  逐行移动\n点击正文定位，按 ⌘R 回到开头。").foregroundStyle(.secondary).lineSpacing(5)
            Text("语音跟随使用本机普通话听写，暂停时关闭麦克风。").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.monospacedDigit().padding(20).frame(width:314).tint(mint).preferredColorScheme(.dark)
    }
}

struct Editor: View {
    @ObservedObject var m: CueModel
    @State var name: String
    @State var bodyText: String
    @FocusState var focused: Bool
    var body: some View {
        VStack(spacing:14) {
            HStack {
                TextField("稿件标题",text:$name).textFieldStyle(.plain).font(.title3.bold())
                Button("粘贴并替换") {
                    if let s = NSPasteboard.general.string(forType:.string) {
                        bodyText = Script.extract(s)
                        name = String(bodyText.prefix(16)).components(separatedBy:.newlines).first ?? ""
                    }
                }
            }
            TextEditor(text:$bodyText).font(.system(size:18)).lineSpacing(6).scrollContentBackground(.hidden)
                .padding(12).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:10)).focused($focused)
            HStack {
                Text("仅保存到本机草稿，不改原文件").foregroundStyle(.secondary)
                Spacer()
                Button("取消") { m.editor = false }.keyboardShortcut(.cancelAction)
                Button("使用这篇稿") {
                    m.replace(bodyText,title:name)
                    m.saveDraft()
                    m.editor = false
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                    .disabled(!Script.extract(bodyText).contains { $0.isLetter || $0.isNumber })
            }
        }.padding(22).frame(width:598,height:448).preferredColorScheme(.dark).onAppear { focused = true }
    }
}

struct Controls: View {
    @ObservedObject var m: CueModel
    var body: some View {
        ZStack {
            HStack(spacing:8) {
                Menu {
                    Button("语音跟随",systemImage:"waveform") { if !m.follow { m.follow = true } }
                    Button("匀速播放",systemImage:"speedometer") { if m.follow { m.follow = false } }
                } label: {
                    HStack(spacing:6) {
                        Image(systemName:m.follow ? "waveform" : "speedometer").font(.system(size:15,weight:.medium)).foregroundStyle(mint)
                        Text(m.follow ? "语音跟随":"匀速播放")
                        
                    }.font(.system(size:13,weight:.medium))
                }.menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize()
                if m.active && m.follow {
                    HStack(spacing:2) {
                        ForEach(0..<5) { i in
                            Capsule().fill(m.level > Float(i)*0.16+0.02 ? mint : .white.opacity(0.15)).frame(width:3,height:CGFloat(5+i*3))
                        }
                    }
                }
                Spacer()
                VStack(alignment:.trailing,spacing:3) {
                    Text(m.clock(m.elapsed)).font(.system(size:16,weight:.medium,design:.monospaced))
                    Text(m.status).font(.system(size:11)).foregroundStyle(dim)
                }.monospacedDigit()
            }
            HStack(spacing:7) {
                Tool(icon:"arrow.counterclockwise",hint:"回到开头 ⌘R") { m.restart() }
                Tool(icon:"chevron.up",hint:"上一行 ↑") { m.go(m.line-1) }
                Button { m.toggle() } label: {
                    HStack(spacing:7) {
                        Image(systemName:m.running ? "pause.fill":"play.fill").font(.system(size:12))
                        Text(m.running ? "暂停" : m.finished ? "再读" : m.elapsed > 0 ? "继续" : "开始").font(.system(size:15,weight:.semibold))
                    }.frame(width:98,height:38).foregroundStyle(paper).background(mint,in:Capsule()).contentShape(Capsule())
                }.buttonStyle(.plain).help("空格键开始或暂停")
                Tool(icon:"chevron.down",hint:"下一行 ↓") { m.go(m.line+1) }
                Tool(icon:"textformat.size",hint:"调整字号和播放设置") { m.settings.toggle() }
            }
        }.padding(.horizontal,21).frame(height:66)
    }
}

struct CueView: View {
    @ObservedObject var m: CueModel
    var body: some View {
        GeometryReader { geo in
            VStack(spacing:0) {
                Header(m:m)
                Reader(m:m).frame(maxWidth:.infinity,maxHeight:.infinity)
                    .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.black,location:0.10),.init(color:.black,location:0.83),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
                    .accessibilityLabel(m.layout.lines.isEmpty ? "空稿" : m.layout.lines[m.line].text)
                    .overlay(alignment:.bottom) {
                        if let msg = m.message {
                            HStack {
                                Text(msg).font(.system(size:13)).fixedSize(horizontal:false,vertical:true)
                                Tool(icon:"xmark",hint:"关闭提示") { m.message = nil }
                            }.padding(.leading,12).padding(.trailing,3).padding(.vertical,3)
                            .background(Color(white:0.18),in:RoundedRectangle(cornerRadius:9)).padding(8)
                        }
                    }
                GeometryReader { strip in
                    ZStack(alignment:.leading) {
                        Rectangle().fill(.white.opacity(0.13)).frame(height:2)
                        Rectangle().fill(mint).frame(width:strip.size.width*m.fraction,height:2)
                    }.frame(height:10).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:0).onChanged { v in
                            let p = Int(min(1,max(0,v.location.x/strip.size.width))*Double(m.total))
                            m.go(m.layout.index(at:p))
                        })
                }.frame(height:10).padding(.horizontal,20)
                if !m.compact { Controls(m:m) }
            }.background(paper.opacity(m.opacity))
            .onChange(of:geo.size.width,initial:true) { _,new in if new != m.width { m.reflow(new) } }
        }.sheet(isPresented:$m.editor) { Editor(m:m,name:m.title,bodyText:m.script) }
        .preferredColorScheme(.dark)
    }
}
