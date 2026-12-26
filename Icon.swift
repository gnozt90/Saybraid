import AppKit
let dir="Saybraid.iconset"
try FileManager.default.createDirectory(atPath:dir,withIntermediateDirectories:true)
for s in [16,32,128,256,512] {
 for scale in [1,2] {
    let n=s*scale
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
    let transform=NSAffineTransform();transform.scale(by:CGFloat(n)/1024);transform.concat()
    let path=NSBezierPath(roundedRect:NSRect(x:64,y:64,width:896,height:896),xRadius:206,yRadius:206)
    NSGradient(starting:NSColor(srgbRed:0.26,green:0.26,blue:0.34,alpha:1),ending:NSColor(srgbRed:0.08,green:0.08,blue:0.12,alpha:1))!.draw(in:path,angle:-70)
    NSColor.white.withAlphaComponent(0.16).setStroke();path.lineWidth=6;path.stroke()
    let gradient=NSGradient(colors:[NSColor(srgbRed:0.64,green:0.61,blue:1,alpha:1),NSColor(srgbRed:0.87,green:0.81,blue:1,alpha:1),NSColor(srgbRed:0.55,green:0.76,blue:1,alpha:1)])!
    for i in 0..<3 {
        let y=CGFloat(i)*8
        func point(_ x:CGFloat,_ dy:CGFloat)->CGPoint {CGPoint(x:512+(x-32)*10.7,y:512-(dy+y-26)*10.7)}
        let line=CGMutablePath()
        line.move(to:point(4,26))
        line.addCurve(to:point(32,18),control1:point(20,26),control2:point(21,6))
        line.addCurve(to:point(60,10),control1:point(43,30),control2:point(44,10))
        let ctx=NSGraphicsContext.current!.cgContext
        ctx.saveGState();ctx.addPath(line.copy(strokingWithWidth:50,lineCap:.round,lineJoin:.round,miterLimit:10));ctx.clip()
        gradient.draw(from:NSPoint(x:180,y:650),to:NSPoint(x:844,y:374),options:[.drawsBeforeStartingLocation,.drawsAfterEndingLocation])
        ctx.restoreGState()
    }
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:dir+"/icon_\(s)x\(s)"+(scale==2 ? "@2x":"")+".png"))
 }
}
