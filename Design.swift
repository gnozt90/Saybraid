import SwiftUI

enum Palette {
    static let canvas=Color(red:0.086,green:0.087,blue:0.10)
    static let rail=Color(red:0.063,green:0.064,blue:0.074)
    static let editor=Color(red:0.138,green:0.139,blue:0.158)
    static let accent=Color(red:0.74,green:0.73,blue:1)
    static let muted=Color(white:0.70)
    static let rule=Color.white.opacity(0.09)
}
struct ThreadMark:View {
    var body:some View {
        Canvas{context,size in
            let unit=size.width/64
            context.scaleBy(x:unit,y:unit)
            for i in 0..<3 {
                let y=CGFloat(i)*8
                var p=Path()
                p.move(to:CGPoint(x:4,y:26+y))
                p.addCurve(to:CGPoint(x:32,y:18+y),control1:CGPoint(x:20,y:26+y),control2:CGPoint(x:21,y:6+y))
                p.addCurve(to:CGPoint(x:60,y:10+y),control1:CGPoint(x:43,y:30+y),control2:CGPoint(x:44,y:10+y))
                context.stroke(p,with:.linearGradient(Gradient(colors:[Color(red:0.64,green:0.61,blue:1),Color(red:0.87,green:0.81,blue:1),Color(red:0.55,green:0.76,blue:1)]),startPoint:.zero,endPoint:CGPoint(x:64,y:38)),style:StrokeStyle(lineWidth:4.6,lineCap:.round))
            }
        }.aspectRatio(64/52,contentMode:.fit).accessibilityHidden(true)
    }
}
struct QuietButton:ButtonStyle {
    var selected=false
    func makeBody(configuration:Configuration)->some View {
        Surface(label:configuration.label,pressed:configuration.isPressed,selected:selected)
    }
    struct Surface:View {
        let label:ButtonStyleConfiguration.Label
        let pressed:Bool
        let selected:Bool
        @State var hover=false
        var body:some View {
            label.contentShape(Rectangle()).background(.white.opacity(pressed ? 0.14 : hover ? 0.09 : selected ? 0.07:0),in:RoundedRectangle(cornerRadius:8))
                .onHover{hover=$0}
        }
    }
}
struct ToolButton:View {
    let label:String
    let icon:String
    let action:()->Void
    init(_ label:String,_ icon:String,action:@escaping()->Void){self.label=label;self.icon=icon;self.action=action}
    var body:some View {
        Button(action:action){Image(systemName:icon).font(.system(size:14)).foregroundStyle(Palette.muted).frame(width:30,height:30)}
            .buttonStyle(QuietButton()).help(label).accessibilityLabel(label)
    }
}
struct ProviderMark:View {
    let route:Route
    var body:some View {
        Image(systemName:route.symbol).font(.system(size:14,weight:.medium)).foregroundStyle(route.tint).frame(width:19,height:19).accessibilityHidden(true)
    }
}
extension Route {
    var symbol:String {
        switch self {
        case .chatgpt:return "circle.hexagongrid"
        case .claude:return "sun.max.fill"
        case .muse:return "infinity"
        case .grok:return "circle.slash"
        default:return "sparkle"
        }
    }
}
