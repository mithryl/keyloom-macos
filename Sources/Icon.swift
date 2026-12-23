// Render the Keyloom keycap mark at each native macOS icon size.
import AppKit

let colors = CGColorSpaceCreateDeviceRGB()
func ink(_ rgb: Int) -> CGColor {
    let components = [16,8,0].map { CGFloat((rgb >> $0) & 255)/255 } + [1]
    return CGColor(colorSpace:colors,components:components)!
}
func draw(_ pixels: Int, _ url: URL) throws {
    let c = CGContext(data:nil,width:pixels,height:pixels,bitsPerComponent:8,bytesPerRow:0,
                      space:colors,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x:CGFloat(pixels)/1024,y:CGFloat(pixels)/1024)
    func tile(_ x:Int,_ y:Int,_ side:Int,_ r:Int,_ values:[Int]) {
        c.saveGState()
        let rect = CGRect(x:x,y:y,width:side,height:side)
        c.addPath(CGPath(roundedRect:rect,cornerWidth:CGFloat(r),cornerHeight:CGFloat(r),transform:nil))
        c.clip()
        let gradient = CGGradient(colorsSpace:colors,colors:values.map(ink) as CFArray,locations:nil)!
        c.drawLinearGradient(gradient,start:CGPoint(x:x,y:y+side),end:CGPoint(x:x+side,y:y),options:[])
        c.restoreGState()
    }
    tile(100,100,824,194,[0x555263,0x15121f,0x393443])
    tile(108,108,808,188,[0x252534,0x090914])
    tile(216,209,592,132,[0x53eeff,0xa484ff,0xff73bc])
    tile(216,246,592,132,[0x434358,0x1d1d2b])
    tile(228,258,568,124,[0x353747,0x11111e])
    c.setLineWidth(65)
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.setStrokeColor(ink(0xf6f6ff))
    c.move(to:CGPoint(x:403,y:390)); c.addLine(to:CGPoint(x:403,y:685))
    c.move(to:CGPoint(x:625,y:685)); c.addLine(to:CGPoint(x:412,y:510))
    c.move(to:CGPoint(x:495,y:573)); c.addLine(to:CGPoint(x:631,y:390))
    c.strokePath()
    let bitmap = NSBitmapImageRep(cgImage:c.makeImage()!)
    try bitmap.representation(using:.png,properties:[:])!.write(to:url)
}
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let suffix = scale == 1 ? "" : "@2x"
        try draw(size*scale,URL(fileURLWithPath:".build/Keyloom.iconset/icon_\(size)x\(size)\(suffix).png"))
    }
}
