import SwiftUI
import WebKit
@main struct Checks {
 @MainActor static func main() async throws {
    let temp=URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
    defer{try? files.removeItem(at:temp)}
    let lib=Library(file:temp)
    defer {try? files.removeItem(at:lib.config)}
    precondition(lib.chat.needsProvider==true)
    let fixture = #" [{"id":"B072BC4C-7A6D-46D5-917F-E74A82514B42","title":"Sample","route":"astra","messages":[],"draft":"","pinned":false,"updated":0}] "#
    let before=try JSONDecoder().decode([ThreadData].self,from:Data(fixture.utf8))
    precondition(!before.isEmpty)
    for (old,new) in [("astra",Route.chatgpt),("neon",.neon),("sonnet",.claude),("muse",.muse),("grok",.grok)] {
        let r=try JSONDecoder().decode(Route.self,from:Data("\"\(old)\"".utf8));precondition(r==new)
    }
    precondition(Set(Route.allCases.map(\.account))==["ChatGPT","Gemini","Claude","Grok Bot","Muse"])
    for r in Route.allCases {
        if let id=r.desktopID {precondition(id == (r == .muse ? "com.meta.endo":"com.anysphere.sand"))}
        else {precondition(["chatgpt.com","claude.ai","gemini.google.com"].contains(r.site!.host!))}
    }
    let g=Route.grok
    precondition(g.site==nil && g.deepLink(String(repeating:"a",count:1001))==nil)
    let link=g.deepLink("Hi? & #")!
    precondition(URLComponents(url:link,resolvingAgainstBaseURL:false)?.queryItems?.first?.value=="Hi? & #")
    let id=lib.selected
    lib.pending[id]=Library.Job(route:.chatgpt,question:"question",context:"question",reply:"sample answer")
    lib.newChat()
    precondition(lib.pending[id]?.reply=="sample answer")
    lib.finish(id,"sample answer")
    precondition(lib.chat.messages.isEmpty)
    lib.selected=id;lib.chats[lib.index].route = .helium;lib.chats[lib.index].thinking = .medium
    let next=Library(file:temp).chat
    precondition(next.messages.count==2 && next.thinking == .medium && next.route == .helium)
    precondition(next.context("next",history:true).contains("sample answer") && next.context("next",history:false)=="next")
    let alpha=Choice(provider:.chatgpt,model:"GPT Test",effort:"Extended")
    let beta=Choice(provider:.claude,model:"Opus Test",effort:"High")
    lib.change(alpha);lib.change(beta)
    precondition(lib.chat.choice(for:.chatgpt)==alpha)
    lib.prefs.preferred=alpha
    lib.update(.claude){$0.confirmed=["Opus Test"];$0.efforts["Opus Test"]=["High"]}
    lib.newChat()
    precondition(lib.chat.choice==alpha)
    let reload=Library(file:temp)
    precondition(reload.chat.choice==alpha && reload.prefs.preferred==alpha && reload.prefs.list(.claude).models==["Opus Test"])
    reload.selected=id
    precondition(reload.chat.choice==beta && reload.chat.choice(for:.chatgpt)==alpha)
    reload.prefs.preferred=nil;reload.newChat()
    precondition(reload.chat.needsProvider==true)
    let web=WKWebView()
    web.loadHTMLString("<html><body>Ready</body></html>",baseURL:nil)
    while web.isLoading {try await Task.sleep(for:.milliseconds(50))}
    for (host,model) in [("chatgpt.com","GPT-6.2"),("claude.ai","Sonnet 5.5"),("gemini.google.com","Helium")] {
        let html="<div role='menu'><button>"+model+"</button><button disabled>"+model+" Plus</button><button>"+model+" Upgrade</button><button>Settings</button><button>High</button></div>"
        let script="document.body.innerHTML=html;"+ChatPage.menuScript.replacingOccurrences(of:"location.origin",with:"'https://"+host+"'")
        for kind in ["model","level"] {
            let args:[String:Any]=["html":html,"host":host,"kind":kind,"wanted":"","allowOpen":false]
            let names=try await web.callAsyncJavaScript(script,arguments:args,in:nil,contentWorld:.defaultClient) as? [String]
            precondition(names==[kind=="model" ? model:"High"],"Bad choices: "+String(describing:names))
        }
    }
    for (host,label) in [("chatgpt.com","GPT-6"),("gemini.google.com","Neon"),("claude.ai","Sonnet 5.5")] {
        let html="""
        <button id='login'>Log in</button><textarea id='prompt-textarea' placeholder='Message'></textarea>
        <button data-testid='profile-button'>Profile</button>
        <button type='button' aria-expanded='false' data-testid='model-picker' aria-controls='models' id='picker'>Select model</button>
        <div hidden id='models' role='menu'>
        <button role='menuitem'>\(label)</button><button aria-disabled='true'>\(label) Premium</button>
        <button><span data-icon='lock'></span>\(label) Private</button><button>\(label) Upgrade</button>
        <button>Settings</button><button>Thinking level</button></div>
        """
        let setup = #"""
        delete globalThis.__tlModels;
        document.body.innerHTML=html;
        globalThis.opens=0;globalThis.choices=0;
        const btn=document.querySelector('#picker'),menu=document.querySelector('#models');
        btn.onclick=()=>{
            menu.hidden=!menu.hidden;
            btn.setAttribute('aria-expanded',String(!menu.hidden));
            if(!menu.hidden){
                globalThis.opens++;
                setTimeout(()=>{menu.insertAdjacentHTML('beforeend','<button role="menuitem">'+label+' Plus</button>')},240);
            }
        };
        menu.onclick=()=>globalThis.choices++;
        """#
        let base=ChatPage.discoveryScript.replacingOccurrences(of:"location.origin",with:"'https://"+host+"'")
        func run(_ prefix:String="",_ code:String?=nil) async throws ->[String:Any]{
            let raw=try await web.callAsyncJavaScript(prefix+"\n"+(code ?? base),arguments:["html":html,"label":label,"host":host,"allowOpen":true],in:nil,contentWorld:.defaultClient)
            return raw as! [String:Any]
        }
        let loggedOut=try await run(setup)
        precondition(loggedOut["state"] as? String=="login")
        let signedIn=try await run("document.querySelector('#login').remove();")
        precondition(signedIn["names"] as? [String]==[label,label+" Plus"],"Unexpected scan "+String(describing:signedIn))
        let repeatScan=try await run()
        precondition(repeatScan["state"] as? String=="done")
        let counters=try await run("", "return {opens:globalThis.opens,choices:globalThis.choices,closed:document.querySelector('#models').hidden};")
        precondition(counters["opens"] as? Int==1 && counters["choices"] as? Int==0 && counters["closed"] as? Bool==true)
        let other=try await run("delete globalThis.__tlModels; document.body.insertAdjacentHTML('beforeend','<div role=menu><button>Auto</button></div>');")
        precondition(other["state"] as? String=="wait")
        let wrong=try await run("",ChatPage.discoveryScript)
        precondition(wrong["state"] as? String=="wait")
    }
    print("PASS · automatic login transition, delayed rows, no option clicks, no repeated opens, locked rows, origin and unrelated popup checks")
    print("PASS · neutral startup, defaults, per-provider selection, model and effort scans with disabled options excluded")
    print("PASS · consumer targets, native apps, Grok Bot links, history migration, pending replies, save and reload, context switching")
 }
}
