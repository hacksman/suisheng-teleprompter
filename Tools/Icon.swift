import AppKit
let folder = URL(fileURLWithPath:CommandLine.arguments[1])
let app = NSApplication.shared
let mint = NSColor(srgbRed:0.40,green:0.94,blue:0.76,alpha:1)
for base in [16,32,128,256,512] {
    for multiple in 1...2 {
        let s = CGFloat(base * multiple)
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(s),pixelsHigh:Int(s),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let ctx = NSGraphicsContext(bitmapImageRep:rep)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        let rect = NSRect(x:s*0.09,y:s*0.09,width:s*0.82,height:s*0.82)
        NSColor(srgbRed:0.067,green:0.085,blue:0.101,alpha:1).setFill()
        let path = NSBezierPath(roundedRect:rect,xRadius:s*0.19,yRadius:s*0.19)
        path.fill()
        NSColor.white.withAlphaComponent(0.22).setStroke()
        path.lineWidth = max(0.5,s/200)
        path.stroke()
        let glyph = NSImage(systemSymbolName:"waveform",accessibilityDescription:nil)!.withSymbolConfiguration(.init(pointSize:s*0.38,weight:.semibold).applying(.init(paletteColors:[mint])))!
        let size = glyph.size
        glyph.draw(in:NSRect(x:(s-size.width)/2,y:(s-size.height)/2,width:size.width,height:size.height))
        NSGraphicsContext.restoreGraphicsState()
        let suffix = multiple == 2 ? "@2x" : ""
        try rep.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
    }
}
