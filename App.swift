import SwiftUI


@main struct SaybraidApp:App {
    @StateObject var library=Library()
    var body:some Scene {
        Window("Saybraid",id:"main"){
            Workspace().environmentObject(library).frame(minWidth:840,minHeight:580).tint(Palette.accent).preferredColorScheme(.dark)
        }.defaultSize(width:1120,height:760).windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing:.newItem){
                Button("New Chat"){if !library.chat.messages.isEmpty || !library.chat.draft.isEmpty || !library.chat.title.isEmpty || library.chat.needsProvider != true {library.newChat()};NSApp.windows.first{$0.title=="Saybraid"}?.makeKeyAndOrderFront(nil)}.keyboardShortcut("n")
                Button("Export Chat…"){library.export()}.keyboardShortcut("e",modifiers:[.command,.shift])
            }
        }
    }
}
struct Workspace:View {
    @EnvironmentObject var lib:Library
    @State var search=""
    @State var accounts=false
    @State var deleting:ThreadData?
    @State var renaming:ThreadData?
    @State var title=""
    @AppStorage("sidebarVisible") var sidebar=false
    @State var picking=false
    var empty:Bool {thread.messages.isEmpty && lib.pending[thread.id]==nil}
    @FocusState var searching:Bool
    func startChat(){
        search=""
        if !empty || !thread.draft.isEmpty || !thread.title.isEmpty || thread.needsProvider != true {lib.newChat()}
        focus=true
    }
    var sidebarButton:some View {
        ToolButton(sidebar ? "Hide sidebar":"Show sidebar","sidebar.left"){
            withAnimation(.easeInOut(duration:0.18)){sidebar.toggle()}
        }.keyboardShortcut("s",modifiers:[.command,.control])
    }
    @FocusState var focus:Bool
    var thread:ThreadData {lib.chat}
    var items:[ThreadData] {
        lib.chats.filter{t in
            guard t.pinned || !t.title.isEmpty || !t.messages.isEmpty || !t.draft.isEmpty || lib.pending[t.id] != nil else{return false}
            return search.isEmpty || t.label.localizedCaseInsensitiveContains(search) || t.draft.localizedCaseInsensitiveContains(search) || t.messages.contains{$0.text.localizedCaseInsensitiveContains(search)}
        }.sorted{a,b in a.pinned != b.pinned ? a.pinned : a.updated>b.updated}
    }
    var body:some View {
        HStack(spacing:0){
            if sidebar {rail.frame(width:230).background(Palette.rail.ignoresSafeArea()).transition(.move(edge:.leading))}
            VStack(spacing:0){
                bar
                if !lib.storageError.isEmpty {Text(lib.storageError).foregroundStyle(.red).padding()}
                if !lib.error.isEmpty {HStack{Text(lib.error).textSelection(.enabled);Spacer();Button("Dismiss"){lib.error=""}}.padding(12).background(.orange.opacity(0.1))}
                if let job=lib.pending[thread.id] {
                    Handoff(job:job,id:thread.id).id(thread.id)
                }else{
                    if empty {
                        Spacer(minLength:8)
                        VStack(spacing:18){
                            ThreadMark().frame(width:54,height:44)
                            Text("What’s on your mind?").font(.system(size:32,weight:.medium)).tracking(-0.8)
                        }.padding(.bottom,28)
                    }else{transcript}
                    composer.frame(maxWidth:680).padding(.horizontal,32).padding(.bottom,empty ? 0:24)
                    if empty {
                        HStack(spacing:12){
                            suggestion("Brainstorm","lightbulb","Help me brainstorm ideas for ")
                            suggestion("Compare","arrow.left.arrow.right","Compare the trade-offs between ")
                            suggestion("Write","pencil","Help me write a concise ")
                        }.padding(.top,14).padding(.bottom,68)
                        Spacer(minLength:8)
                    }
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Palette.canvas.ignoresSafeArea())
        }
        .background(Palette.canvas.ignoresSafeArea())
        .background {
            Button("Search conversations"){
                sidebar=true
                DispatchQueue.main.async{searching=true}
            }.keyboardShortcut("f",modifiers:[.command,.shift]).hidden()
        }
        .sheet(isPresented:$accounts){Accounts()}
        .alert("Delete this chat?",isPresented:Binding(get:{deleting != nil},set:{if !$0{deleting=nil}}),presenting:deleting){t in
            Button("Delete",role:.destructive){lib.remove(t.id)};Button("Cancel",role:.cancel){}
        }message:{t in Text("“"+t.label+"” will be removed from this Mac.")}
        .alert("Rename chat",isPresented:Binding(get:{renaming != nil},set:{if !$0{renaming=nil}}),presenting:renaming){t in
            TextField("Chat title",text:$title)
            Button("Save"){if let i=lib.chats.firstIndex(where:{$0.id==t.id}){lib.chats[i].title=title}}
            Button("Cancel",role:.cancel){}
        }
        .onChange(of:lib.selected){focus=true}
        .onAppear{focus=true}
    }
    var rail:some View {
        VStack(alignment:.leading,spacing:12){
            HStack(spacing:8){
                ThreadMark().frame(width:24,height:20)
                Text("Saybraid").font(.system(size:15,weight:.semibold))
                Spacer()
                sidebarButton
            }.padding(.leading,7).frame(height:40)
            Button{startChat()}label:{
                HStack(spacing:9){
                    Image(systemName:"square.and.pencil")
                    Text("New chat").fontWeight(.medium)
                    Spacer()
                    Text("⌘N").font(.caption).foregroundStyle(Palette.muted)
                }.padding(.horizontal,11).frame(height:35)
            }.buttonStyle(QuietButton(selected:true))
            HStack(spacing:9){
                Image(systemName:"magnifyingglass")
                TextField("Search chats",text:$search).focused($searching).textFieldStyle(.plain)
                if !search.isEmpty {Button{search=""}label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain).accessibilityLabel("Clear search")}
            }.foregroundStyle(Palette.muted).padding(.horizontal,11).frame(height:32)
             .background(.white.opacity(searching ? 0.065:0),in:RoundedRectangle(cornerRadius:8))
             .help("Search chats (⇧⌘F)")
            ScrollView{
                LazyVStack(alignment:.leading,spacing:3){
                    ForEach([true,false],id:\.self){pinned in
                        let rows=items.filter{$0.pinned==pinned}
                        if !rows.isEmpty{
                            Text(pinned ? "Pinned" : search.isEmpty ? "Recent":"Results").font(.system(size:12,weight:.medium)).foregroundStyle(.secondary).padding(.horizontal,10).padding(.top,12).padding(.bottom,5)
                            ForEach(rows){t in
                                Button{lib.selected=t.id;focus=true}label:{
                                    HStack(spacing:9){
                                        Image(systemName:t.pinned ? "pin.fill":"bubble.left").font(.system(size:12)).foregroundStyle(t.id==lib.selected ? Palette.accent:Palette.muted)
                                        if t.title.isEmpty && !t.draft.isEmpty {
                                            Text("Draft").font(.caption).foregroundStyle(Palette.accent)
                                            Text(t.draft).lineLimit(1)
                                        }else{Text(t.label).lineLimit(1)}
                                        Spacer(minLength:0)
                                        if lib.pending[t.id] != nil {Circle().fill(Palette.accent).frame(width:6,height:6).help("Waiting for reply")}
                                    }.padding(.horizontal,10).frame(height:33)
                                }.buttonStyle(QuietButton(selected:t.id==lib.selected)).contextMenu{actions(t)}
                                .accessibilityAddTraits(t.id==lib.selected ? .isSelected:[])
                            }
                        }
                    }
                    if items.isEmpty && !search.isEmpty {Text("No matching chats").foregroundStyle(.secondary).padding(10)}
                }
            }
            Rectangle().fill(Palette.rule).frame(height:1)
            Button{accounts=true}label:{
                HStack(spacing:10){Image(systemName:"person.crop.circle").font(.system(size:16));Text("Accounts");Spacer();Image(systemName:"chevron.right").font(.caption)}
                    .foregroundStyle(Palette.muted).padding(.horizontal,10).frame(height:34)
            }.buttonStyle(QuietButton()).help("Accounts & connections")
        }.padding(.horizontal,12).padding(.top,6).padding(.bottom,12)
    }
    @ViewBuilder func actions(_ t:ThreadData)->some View {
        Button("Rename…"){title=t.label;renaming=t}
        Button(t.pinned ? "Unpin":"Pin"){if let i=lib.chats.firstIndex(where:{$0.id==t.id}){lib.chats[i].pinned.toggle()}}
        Button("Delete…",role:.destructive){deleting=t}
    }
    var bar:some View {
        HStack(spacing:6){
            if !sidebar {
                sidebarButton
                ToolButton("New chat","square.and.pencil"){startChat()}
            }
            if !empty || !thread.title.isEmpty {Text(thread.label).font(.headline).lineLimit(1).padding(.leading,6)}
            Spacer()
            if !sidebar {ToolButton("Accounts","person.crop.circle"){accounts=true}}
            Menu{
                Button("Copy & open externally"){lib.send(manual:true)}.disabled(thread.draft.isEmpty || thread.needsProvider==true || lib.pending[thread.id] != nil)
                Button("Export Markdown…"){lib.export()}
                Divider()
                actions(thread)
            }label:{Image(systemName:"ellipsis").font(.system(size:16,weight:.medium)).foregroundStyle(Palette.muted).frame(width:30,height:30)}
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("Chat actions").help("Chat actions")
        }.padding(.horizontal,18).frame(height:50)
    }
    var transcript:some View {
        ScrollViewReader{proxy in
            ScrollView{
                VStack(alignment:.leading,spacing:22){
                    ForEach(thread.messages){turn in
                        if let r=turn.route {
                            VStack(alignment:.leading,spacing:8){
                                HStack(spacing:7){
                                    ProviderMark(route:r)
                                    Text(r.account).font(.headline)
                                    if let c=turn.requested,c.model != nil || c.effort != nil {
                                        Text("Requested · "+[c.model,c.effort].compactMap{$0}.joined(separator:" · ")).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                    ToolButton("Copy reply","doc.on.doc"){copyText(turn.text)}
                                }
                                messageText(turn.text)
                            }
                        }else{
                            HStack{
                                Spacer(minLength:42)
                                messageText(turn.text).padding(.horizontal,17).padding(.vertical,12)
                                    .background(Palette.editor,in:RoundedRectangle(cornerRadius:18))
                                    .contextMenu{Button("Copy message"){copyText(turn.text)}}
                            }
                        }
                    }
                    Color.clear.frame(height:1).id("end")
                }.frame(maxWidth:680).padding(.horizontal,32).padding(.vertical,18).frame(maxWidth:.infinity)
            }.onChange(of:thread.messages.count){proxy.scrollTo("end")}.onChange(of:lib.pending[thread.id] != nil){proxy.scrollTo("end")}.onChange(of:thread.id){proxy.scrollTo("end")}.onAppear{proxy.scrollTo("end")}
        }
    }
    func messageText(_ text:String)->some View {
        Text(text).font(.system(size:15)).lineSpacing(5).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
    }
    func suggestion(_ label:String,_ icon:String,_ text:String)->some View {
        Button{lib.chats[lib.index].draft=text;focus=true}label:{
            Label(label,systemImage:icon).foregroundStyle(Palette.muted).padding(.horizontal,10).frame(height:30)
        }.buttonStyle(QuietButton()).disabled(!thread.draft.isEmpty).help("Start a "+label.lowercased()+" prompt")
    }
    func submit(){
        if thread.needsProvider==true {picking=true}
        else {lib.send(manual:false)}
    }
    var composer:some View {
        VStack(alignment:.leading,spacing:16){
            TextField("Write a message…",text:Binding(get:{lib.chat.draft},set:{lib.chats[lib.index].draft=$0}),axis:.vertical)
                .focused($focus).lineLimit(2...6).font(.system(size:16)).textFieldStyle(.plain)
                .padding(.horizontal,6).padding(.top,6).onSubmit{submit()}.accessibilityLabel("Message")
            HStack(spacing:10){
                Button{picking.toggle()}label:{
                    HStack(spacing:7){
                        if thread.needsProvider==true {Image(systemName:"square.stack.3d.up").foregroundStyle(Palette.accent)}
                        else {ProviderMark(route:thread.route)}
                        Text(thread.needsProvider==true ? "Choose provider":thread.choice.title).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                        Image(systemName:"chevron.down").font(.system(size:10,weight:.semibold)).foregroundStyle(Palette.muted)
                    }.padding(.horizontal,11).frame(height:32)
                }.buttonStyle(QuietButton(selected:true)).help("Choose provider, model and thinking level")
                    .popover(isPresented:$picking){ModelPanel().environmentObject(lib)}
                if let effort=thread.choice.effort,thread.needsProvider != true {
                    Button(effort){picking=true}.buttonStyle(.plain).font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer(minLength:2)
                Toggle(isOn:$lib.share){Text("Share history").font(.system(size:12)).foregroundStyle(Palette.muted)}
                    .toggleStyle(.switch).controlSize(.mini).fixedSize().accessibilityLabel("Share recent history")
                    .help("Include up to 60,000 characters of this chat with the next message, including other providers’ replies.")
                let ready = !thread.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
                Button{submit()}label:{
                    Image(systemName:"arrow.up").font(.system(size:16,weight:.semibold)).foregroundStyle(Palette.canvas)
                        .frame(width:34,height:34).background(ready ? Palette.accent : Color(white:0.52),in:Circle())
                }.buttonStyle(.plain).disabled(!ready).keyboardShortcut(.return,modifiers:.command)
                    .accessibilityLabel(thread.needsProvider==true ? "Choose provider":"Continue in "+thread.route.account).help("Continue (⌘↩)")
            }
        }.padding(14).background(Palette.editor,in:RoundedRectangle(cornerRadius:20,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:20,style:.continuous).stroke(focus ? Palette.accent.opacity(0.30):Palette.rule))
            .shadow(color:.black.opacity(0.12),radius:16,y:6)
    }
}
struct Accounts:View {
    @State var connect:Route?
    @Environment(\.dismiss) var close
    @EnvironmentObject var lib:Library
    var body:some View {
        VStack(alignment:.leading,spacing:18){
            Text("Accounts").font(.title2.weight(.semibold))
            Text("Sign in here to detect models. Browser sessions are separate.").foregroundStyle(Palette.muted).fixedSize(horizontal:false,vertical:true)
            VStack(spacing:0){
                ForEach(Route.providers){r in
                    HStack(spacing:12){
                        ProviderMark(route:r)
                        VStack(alignment:.leading,spacing:3){
                            Text(r.account).fontWeight(.medium)
                            let n=lib.prefs.list(r).scanned.count
                            Text(n>0 ? "\(n) detected" : r.site?.host ?? "Mac app").font(.caption).foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        if r.site != nil {Button("Sign in & sync…"){connect=r}}
                        else{Button("Open app"){lib.openExternal(r)}}
                    }.frame(height:56)
                    if r != .grok {Divider()}
                }
            }.padding(.horizontal,16).background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:14))
            DisclosureGroup("History and privacy"){
                Text("Share history includes up to 60,000 characters from this chat, including replies from other providers. External handoffs copy the prompt to your clipboard.").font(.callout).foregroundStyle(Palette.muted).fixedSize(horizontal:false,vertical:true).padding(.vertical,6)
            }
            HStack{
                Button{NSWorkspace.shared.open(URL(fileURLWithPath:root))}label:{Label("Local files",systemImage:"folder")}.buttonStyle(.plain).foregroundStyle(Palette.muted)
                Spacer()
                Button("Done"){close()}.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width:458).sheet(item:$connect){r in ManageModels(route:r).environmentObject(lib)}
    }
}
