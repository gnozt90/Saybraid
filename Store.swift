import SwiftUI
func copyText(_ text:String){NSPasteboard.general.clearContents();NSPasteboard.general.setString(text,forType:.string)}
@MainActor final class Library:ObservableObject {
    @Published var chats=[ThreadData]() {didSet{save()}}
    @Published var selected=UUID(){didSet{UserDefaults.standard.set(selected.uuidString,forKey:"last")}}
    @Published var error=""
    @Published var storageError=""
    @Published var pending=[UUID:Job]()
    @Published var share=true
    @Published var prefs=Preferences(){didSet{
        do {try JSONEncoder().encode(prefs).write(to:config,options:.atomic)}
        catch {self.error="Could not save model preferences."}
    }}
    var config:URL {file.deletingPathExtension().appendingPathExtension("models.json")}
    func change(_ selection:Choice){
        var t=chat;t.select(selection);chats[index]=t
    }
    func fresh()->ThreadData {
        var t=ThreadData()
        if let chosen=prefs.preferred {t.select(chosen)}else{t.needsProvider=true}
        return t
    }
    func update(_ r:Route,_ edit:(inout ModelList)->Void){
        var list=prefs.list(r);edit(&list)
        prefs.catalog[r.provider.rawValue]=list
    }
    var blocked=false
    let file:URL
    struct Job {var route:Route;var question:String;var context:String;var level:Thinking?;var reply="";var page:ChatPage?;var requested:Choice?}
    var index:Int {chats.firstIndex{$0.id==selected} ?? 0}
    var chat:ThreadData {chats[index]}
    init(file:URL=URL(fileURLWithPath:root+"/history.json")){
        self.file=file
        if let data=try? Data(contentsOf:config),let saved=try? JSONDecoder().decode(Preferences.self,from:data){prefs=saved}
        do{
            try files.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            if files.fileExists(atPath:file.path) {chats=try JSONDecoder().decode([ThreadData].self,from:Data(contentsOf:file))}
        }catch{blocked=true;storageError="History could not be read. Original file preserved. Changes will not be saved."}
        for i in chats.indices where chats[i].needsProvider==nil && chats[i].choices==nil && chats[i].messages.isEmpty && chats[i].draft.isEmpty {
            chats[i].needsProvider=true
            chats[i].route = .chatgpt
            chats[i].thinking=nil
        }
        if chats.isEmpty {chats=[fresh()]}
        selected=chats.first{$0.id.uuidString==UserDefaults.standard.string(forKey:"last")}?.id ?? chats[0].id
    }
    func save(){
        guard !blocked else{return}
        do {
            try JSONEncoder().encode(chats).write(to:file,options:.atomic)
            try files.setAttributes([.posixPermissions:0o600],ofItemAtPath:file.path)
            storageError=""
        }catch{storageError="Could not save chat history. Check disk permissions."}
    }
    func newChat(){
        let t=fresh();chats.insert(t,at:0);selected=t.id
    }
    func remove(_ id:UUID){
        stop(id); chats.removeAll{$0.id==id}
        if chats.isEmpty {chats=[fresh()]}
        if selected==id {selected=chats[0].id}
    }
    func stop(_ id:UUID){pending[id]=nil}
    func send(manual:Bool){
        let t=chat,q=t.draft.trimmingCharacters(in:.whitespacesAndNewlines)
        guard t.needsProvider != true,pending[t.id]==nil,!q.isEmpty else{return}
        let context=t.context(q,history:share)
        pending[t.id]=Job(route:t.route,question:q,context:context,level:nil,requested:t.choice)
        error=""
        if t.route.site != nil && !manual {pending[t.id]?.page=ChatPage(t.route)}
        if t.route.desktopID != nil || manual {openExternal(t.route,context)}
    }
    func openExternal(_ r:Route,_ text:String=""){
        if !text.isEmpty {copyText(text)}
        if let url=r.site {NSWorkspace.shared.open(url);return}
        guard let bundle=r.desktopID,let app=NSWorkspace.shared.urlForApplication(withBundleIdentifier:bundle) else {
            error="Install "+r.name+" to open this conversation.";return
        }
        if let url=r.deepLink(text){
            NSWorkspace.shared.open([url],withApplicationAt:app,configuration:.init()){_,problem in
                if problem != nil {DispatchQueue.main.async{self.error="Open Grok Bot and paste the copied prompt."}}
            }
        }else{NSWorkspace.shared.openApplication(at:app,configuration:.init(),completionHandler:nil)}
    }
    func finish(_ id:UUID,_ answer:String){
        guard !answer.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,let job=pending.removeValue(forKey:id),let i=chats.firstIndex(where:{$0.id==id}) else{return}
        var t=chats[i]
        if t.title.isEmpty {t.title=String(job.question.replacingOccurrences(of:"\n",with:" ").prefix(52))}
        t.messages += [Turn(text:job.question),Turn(route:job.route.gemini ? .auto : job.route,text:answer,manual:true,requested:job.requested)]
        t.draft="";t.updated=Date();chats[i]=t
    }
    func export(){
        let panel=NSSavePanel();panel.nameFieldStringValue="Saybraid.md"
        if panel.runModal() == .OK,let url=panel.url {
            let text="# "+chat.label+"\n\n"+chat.messages.map{"## "+($0.route?.account ?? "You")+($0.requested.map{" (requested "+$0.label+")"} ?? "")+"\n\n"+$0.text}.joined(separator:"\n\n")
            do{try text.write(to:url,atomically:true,encoding:.utf8)}catch{self.error=error.localizedDescription}
        }
    }
}
