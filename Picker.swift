import SwiftUI

struct ModelPanel:View {
    @EnvironmentObject var lib:Library
    @Environment(\.dismiss) var dismiss
    @State private var editing:Choice?
    @State private var managing=false
    var body:some View {
        VStack(alignment:.leading,spacing:8){
            if let c=editing {details(c)}
            else {
                Text("Providers").font(.headline).padding(.horizontal,9).padding(.top,4)
                VStack(spacing:2){
                    ForEach(Route.providers){r in
                        let active=lib.chat.needsProvider != true && r==lib.chat.route.provider
                        let saved=lib.chat.choice(for:r)
                        Button{editing=saved}label:{
                            HStack(spacing:9){
                                ProviderMark(route:r)
                                Text(r.account).fontWeight(.medium).fixedSize()
                                Spacer(minLength:6)
                                Text(r == .grok ? "Automatic":r == .muse ? "Mac app":saved.model ?? "Default")
                                    .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                                Image(systemName:"chevron.right").font(.system(size:10,weight:.medium)).foregroundStyle(.secondary)
                            }.padding(.horizontal,10).frame(height:36)
                        }.buttonStyle(QuietButton(selected:active)).accessibilityAddTraits(active ? .isSelected:[])
                    }
                }
                Divider()
                HStack{
                    Text("New chats").foregroundStyle(.secondary)
                    Spacer()
                    Menu{
                        Button("Ask each time"){lib.prefs.preferred=nil}
                        if lib.chat.needsProvider != true {
                            Button("Use "+lib.chat.choice.label){lib.prefs.preferred=lib.chat.choice}
                        }
                    }label:{Text(lib.prefs.preferred?.label ?? "Ask each time").lineLimit(1)}
                    .menuStyle(.borderlessButton).fixedSize(horizontal:false,vertical:true).frame(maxWidth:180,alignment:.trailing)
                }.padding(.horizontal,9).padding(.vertical,3)
            }
        }.frame(width:286).padding(12).preferredColorScheme(.dark)
        .sheet(isPresented:$managing){if let r=editing?.provider{ManageModels(route:r).environmentObject(lib)}}
    }
    @ViewBuilder func details(_ choice:Choice)->some View {
        let r=choice.provider
        let list=lib.prefs.list(r)
        HStack(spacing:6){
            ToolButton("Back to providers","chevron.left"){editing=nil}
            ProviderMark(route:r)
            Text(r.account).font(.headline)
            Spacer()
            if r.site != nil {
                Button("Sign in & sync…"){managing=true}.buttonStyle(.link)
            }
        }
        if r.site != nil {
            Divider()
            ScrollView{
                VStack(spacing:2){
                    option(nil,choice)
                    ForEach(list.models,id:\.self){model in option(model,choice)}
                }
            }.frame(height:min(174,CGFloat(list.models.count+1)*36))
            if let model=choice.model,!list.models.contains(model){
                Text("Saved preference · "+model+" (unconfirmed)").font(.caption).foregroundStyle(.secondary)
            }else if list.models.isEmpty {
                Text("Sign in to find models on your plan.").font(.caption).foregroundStyle(.secondary).padding(.horizontal,8)
            }
            let levels=list.efforts[choice.model ?? ""] ?? []
            if !levels.isEmpty{
                Picker("Thinking",selection:Binding(get:{choice.effort ?? ""},set:{value in editing?.effort=value.isEmpty ? nil:value})){
                    Text("Default").tag("")
                    ForEach(levels,id:\.self){value in Text(value).tag(value)}
                }.padding(.horizontal,6)
            }
        }else{
            Text(r == .grok ? "Grok Bot chooses a model for each task." : "Continue in the Muse app. Muse manages the model.").foregroundStyle(Palette.muted).fixedSize(horizontal:false,vertical:true).padding(8)
        }
        Divider()
        HStack {
            Button{lib.prefs.preferred=lib.prefs.preferred==choice ? nil:choice}label:{
                Label(lib.prefs.preferred==choice ? "Default":"Set as default",systemImage:lib.prefs.preferred==choice ? "star.fill":"star")
            }.buttonStyle(.plain).help("Default for new chats")
            Spacer()
            Button("Use "+r.account){lib.change(choice);dismiss()}.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
        }.padding(5)
    }
    func option(_ name:String?,_ choice:Choice)->some View {
        let active=choice.model==name
        return Button{
            let old=lib.chat.choice(for:choice.provider)
            editing=Choice(provider:choice.provider,model:name,effort:active ? choice.effort:old.model==name ? old.effort:nil)
        }label:{
            HStack{Text(name ?? "Service default").lineLimit(1);Spacer();if active{Image(systemName:"checkmark").foregroundStyle(Palette.accent)}}
                .padding(.horizontal,10).frame(height:33)
        }.buttonStyle(QuietButton(selected:active)).accessibilityAddTraits(active ? .isSelected:[])
    }
}

extension Route {
    var tint:Color {switch self {case .chatgpt:return .teal;case .claude:return .orange;case .muse:return .purple;case .grok:return Palette.muted;default:return .blue}}
}
