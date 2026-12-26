import AppKit
import Foundation
let ids = ["stereo","scope","terrain","trace","prism","grain"]
let bounds = NSRect(x:0,y:0,width:1004,height:30)
func pixels(mode: String, palette: String, fx: ExtendedStyleFX, brightness: CGFloat) -> (Int,Int,Int,Int) {
    guard let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:2008,pixelsHigh:60,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0), let context=NSGraphicsContext(bitmapImageRep:rep) else { fatalError("Unable to create bitmap") }
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current=context
    context.cgContext.scaleBy(x:2,y:2)
    NSColor.black.setFill(); bounds.fill()
    ExtendedStyleRenderer.draw(mode:mode,palette:palette,fx:fx,in:bounds,brightness:brightness)
    context.flushGraphics(); NSGraphicsContext.restoreGraphicsState()
    guard let p=rep.bitmapData else { fatalError("No pixels") }
    var count=0, left=0, right=0, sig=0
    for y in 0..<rep.pixelsHigh { for x in 0..<rep.pixelsWide {
        let i=y*rep.bytesPerRow+x*4
        if p[i] > 2 || p[i+1] > 2 || p[i+2] > 2 {
            count += 1; if x < rep.pixelsWide/2 { left += 1 } else { right += 1 }
            sig = (sig &* 131 &+ Int(p[i]) &* 3 &+ Int(p[i+1]) &* 5 &+ Int(p[i+2]) &* 7) & 0x7FFFFFFF
        }
    } }
    return(count,left,right,sig)
}
for id in ids {
    let empty=ExtendedStyleFX(); empty.activate(id)
    let cold=Metrics()
    for _ in 0..<60 { empty.update(dt:1.0/60,metrics:cold,fresh:false,level:0,kick:0) }
    let fx=ExtendedStyleFX(); fx.activate(id)
    var m=Metrics(); m.level=0.1; m.leftRMS=0.18; m.rightRMS=0; m.stereoAvailable=true
    m.bands=(0..<32).map { Float(0.2 + 0.5*abs(sin(Double($0)*0.21))) }
    m.scopeMin=(0..<128).map { -0.09 * Float(abs(sin(Double($0)*0.31))) }
    m.scopeMax=m.scopeMin.map { -$0 }; m.scopeHighFirst=[Bool](repeating:false,count:128)
    for _ in 0..<120 { fx.update(dt:1.0/60,metrics:m,fresh:true,level:0.5,kick:0.5) }
    for (_, palette) in StyleCatalog.paletteList(id) {
        precondition(pixels(mode:id,palette:palette,fx:empty,brightness:1).0 == 0,"Silent \(id) lit pixels")
        let lit=pixels(mode:id,palette:palette,fx:fx,brightness:1)
        precondition(lit.0 > 50,"Active \(id)/\(palette) did not render")
        precondition(pixels(mode:id,palette:palette,fx:fx,brightness:0).0 == 0,"Zero brightness \(id) lit pixels")
        if id == "stereo" { precondition(lit.1 > 50 && lit.2 == 0,"Right side lit without right-channel input") }
        if palette.hasSuffix("RGB") && id != "stereo" {
            // 同一份音频信号，晚 0.75 秒渲染：画面颜色必须不同，证明色相随时间流动而不是钉在固定位置。
            let later=ExtendedStyleFX(); later.activate(id)
            for _ in 0..<120 { later.update(dt:1.0/60,metrics:m,fresh:true,level:0.5,kick:0.5) }
            for _ in 0..<45 { later.update(dt:1.0/60,metrics:m,fresh:true,level:0.5,kick:0.5) }
            let moved=pixels(mode:id,palette:palette,fx:later,brightness:1)
            precondition(moved.0 > 50 && moved.3 != lit.3,"\(id)/\(palette) colors must flow over time")
        }
    }
    print("Rendered and checked all palettes: \(id)")
}
