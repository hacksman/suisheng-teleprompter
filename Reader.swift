import SwiftUI

let mint = Color(red:0.40,green:0.94,blue:0.76)
let paper = Color(red:0.058,green:0.069,blue:0.083)
let dim = Color.white.opacity(0.60)

struct Reader: NSViewRepresentable {
    @ObservedObject var m: CueModel
    func makeNSView(context: Context) -> Page { Page() }
    func updateNSView(_ page: Page, context: Context) { page.sync(m) }
}

final class Page: NSView {
    weak var model: CueModel?
    private var current = 0
    private var displayLine = 0.0
    private var scroll = 0.0
    private var motion: Timer?
    private var lastScroll: TimeInterval = 0
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    private var step: CGFloat { (model?.fontSize ?? 38)*1.58 }
    private var anchor: CGFloat { min(bounds.height*0.34,step*1.25) }
    private func y(_ row: Int) -> Double { anchor + (Double(row)-displayLine)*step }
    func sync(_ m: CueModel) {
        model = m
        let line = m.line
        if line != current {
            motion?.invalidate()
            current = line
            let old = displayLine
            let t0 = ProcessInfo.processInfo.systemUptime
            if abs(Double(line)-old) > 2 || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { displayLine = Double(line) }
            else {
                let timer = Timer(timeInterval:1/60.0,repeats:true) { [weak self] timer in
                    MainActor.assumeIsolated {
                        guard let self else { timer.invalidate(); return }
                        let t = min(1,(ProcessInfo.processInfo.systemUptime-t0)/0.19)
                        self.displayLine = Double(line) + (old-Double(line))*pow(1-t,3)
                        self.needsDisplay = true
                        if t >= 1 { timer.invalidate() }
                    }
                }
                motion = timer
                RunLoop.main.add(timer,forMode:.common)
            }
        }
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        guard let m = model, !m.layout.lines.isEmpty else { return }
        let font = m.font
        let tint = NSColor(srgbRed:0.40,green:0.94,blue:0.76,alpha:1)
        let left = CGFloat(44)
        let right = min(m.layout.lines.count-1,current+Int(bounds.height/step)+3)
        guard right >= current else { return }
        for i in max(0,current-4)...right {
            let row = m.layout.lines[i], offset = i-current
            let center = y(i)
            guard center > -step && center < bounds.height+step else { continue }
            let alpha: CGFloat = offset < 0 ? 0.30 : offset == 0 ? 1 : offset == 1 ? 0.69 : offset == 2 ? 0.43 : 0.25
            let string = NSMutableAttributedString(string:row.text,attributes:[
                .font:font,.foregroundColor:NSColor.white.withAlphaComponent(alpha)])
            if offset == 0 {
                let n = min(row.cuts.count,m.position-row.start)
                if n > 0 {
                    let count = n == row.cuts.count ? string.length : row.cuts[n-1]
                    string.addAttribute(.foregroundColor,value:tint,range:NSRange(location:0,length:count))
                }
                if let arrow = NSImage(systemSymbolName:"arrowtriangle.right.fill",accessibilityDescription:"当前行")?.withSymbolConfiguration(.init(pointSize:13,weight:.semibold)) {
                    let mark = arrow.copy() as! NSImage
                    mark.lockFocus()
                    tint.setFill()
                    NSRect(origin:.zero,size:mark.size).fill(using:.sourceAtop)
                    mark.unlockFocus()
                    mark.draw(at:NSPoint(x:16,y:anchor-mark.size.height/2),from:.zero,operation:.sourceOver,fraction:1)
                }
            }
            let size = string.size()
            let scale = min(1,(bounds.width-left-22)/max(1,size.width))
            NSGraphicsContext.saveGraphicsState()
            if let ctx = NSGraphicsContext.current?.cgContext {
                ctx.translateBy(x:left,y:center)
                ctx.scaleBy(x:scale,y:scale)
            }
            string.draw(at:NSPoint(x:0,y:-size.height/2))
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        let target = Int(round((p.y-anchor)/step + displayLine))
        guard let m = model,m.layout.lines.indices.contains(target) else { return }
        m.go(target)
    }
    override func scrollWheel(with event: NSEvent) {
        guard let m = model,event.momentumPhase.isEmpty else { return }
        if event.timestamp-lastScroll > 0.25 { scroll = 0 }
        lastScroll = event.timestamp
        scroll += event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 45)
        if abs(scroll) >= 38 { m.go(current + (scroll > 0 ? -1 : 1)); scroll = 0 }
    }
}
