import SwiftUI
import WebKit

@MainActor final class ChatPage:NSObject,ObservableObject,WKNavigationDelegate,WKUIDelegate {
    @Published var status=""
    @Published var host=""
    @Published var detection=""
    var reading=false
    var navigationID=UUID()
    func webView(_ w:WKWebView,didStartProvisionalNavigation navigation:WKNavigation!){
        navigationID=UUID();detection="";status=""
    }
    let view=WKWebView()
    let route:Route
    init(_ r:Route){
        route=r
        super.init()
        view.navigationDelegate=self;view.uiDelegate=self
        view.allowsBackForwardNavigationGestures=true
        if let url=r.site {view.load(URLRequest(url:url))}
    }
    func webView(_ w:WKWebView, didCommit navigation:WKNavigation!){host=w.url?.host ?? ""}
    func webView(_ w:WKWebView, didFinish navigation:WKNavigation!){host=w.url?.host ?? ""}
    func webView(_ w:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){
        if (error as NSError).code != NSURLErrorCancelled {status="Page unavailable. Try your browser."}
    }
    func webView(_ w:WKWebView,createWebViewWith configuration:WKWebViewConfiguration,for action:WKNavigationAction,windowFeatures:WKWindowFeatures)->WKWebView?{
        if let url=action.request.url,url.scheme=="https" {w.load(action.request)}
        return nil
    }
    func act(_ operation:String,job:Library.Job,receive:@escaping(String)->Void){
        guard let host=route.site?.host,view.url?.host==host else{status="Finish signing in on the service’s chat page first.";return}
        let script = #"""
        if (location.origin !== "https://" + host) return "";
        const visible = e => e.getClientRects().length && !e.disabled && e.getAttribute("aria-disabled") !== "true";
        const find = s => [...document.querySelectorAll(s)].filter(visible);
        if (op === "reply") {
            const selector = host === "chatgpt.com" ? '[data-message-author-role="assistant"]' :
              host === "claude.ai" ? '[data-testid="assistant-message"],.font-claude-response' :
              'model-response .model-response-text,model-response message-content';
            return find(selector).at(-1)?.innerText?.trim() || "";
        }
        if (op === "fill") {
            const box=find('#prompt-textarea,rich-textarea [contenteditable=true],div.ProseMirror[contenteditable=true],div[contenteditable=true][role=textbox],textarea[placeholder]').at(-1);
            if (!box) return "Select the chat input and paste the prompt manually.";
            if ((box.value || box.innerText || "").trim()) return "The composer already has text. Review it first.";
            box.focus();
            return document.execCommand("insertText",false,promptText) ? "Review the draft and send it in the chat page." : "Use Copy prompt, then paste into the chat page.";
        }
        return "";
        """#
        let args:[String:Any]=["host":host,"op":operation,"promptText":operation=="fill" ? job.context:""]
        view.callAsyncJavaScript(script,arguments:args,in:nil,in:.defaultClient){[weak self] result in
            guard case .success(let raw)=result,let value=raw as? String,!value.isEmpty else{
                self?.status=operation=="reply" ? "No reply found. Copy and paste the answer below." : "Use the controls on the chat page.";return
            }
            if operation=="reply" {receive(value);self?.status="Review the answer before saving."}
            else {self?.status=value}
        }
    }
}
struct WebChat:NSViewRepresentable {
    let page:ChatPage
    func makeNSView(context:Context)->WKWebView{page.view}
    func updateNSView(_ view:WKWebView,context:Context){}
}
struct Handoff:View {
    @EnvironmentObject var lib:Library
    let job:Library.Job
    let id:UUID
    @StateObject var page:ChatPage
    @State var preview=false
    init(job:Library.Job,id:UUID){self.job=job;self.id=id;_page=StateObject(wrappedValue:job.page ?? ChatPage(job.route))}
    var reply:Binding<String>{Binding(get:{lib.pending[id]?.reply ?? ""},set:{lib.pending[id]?.reply=$0})}
    func act(_ op:String){page.act(op,job:job){text in reply.wrappedValue=text}}
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            HStack(spacing:8) {
                ProviderMark(route:job.route)
                Text(job.route.account).font(.headline)
                Text(page.detection.isEmpty ? page.host : page.detection).font(.caption).lineLimit(1).foregroundStyle(.secondary)
                Spacer()
                Menu{
                    Button("View prompt…"){preview=true}
                    Button("Copy prompt"){copyText(job.context)}
                    Button(job.route.site==nil ? "Reopen app":"Copy & open in browser"){lib.openExternal(job.route,job.context)}
                }label:{Label("Prompt",systemImage:"doc.text")}.menuStyle(.borderlessButton).fixedSize()
                ToolButton("Cancel and return to draft","xmark"){lib.stop(id)}
            }
            if job.route.site != nil {
                HStack {
                    Button("Insert draft"){act("fill")}.buttonStyle(.borderedProminent)
                    if let name=job.requested?.model {Button("Select "+name){page.readMenu("model",wanted:name){_ in}}.lineLimit(1)}
                    if let level=job.requested?.effort {Button("Try "+level){page.readMenu("level",wanted:level){_ in}}.lineLimit(1)}
                    Spacer()
                    Button("Get latest reply"){act("reply")}.disabled(!job.reply.isEmpty)
                }
                Text(page.status.isEmpty ? "Review and send on the site, then bring the reply back here." : page.status).font(.caption).foregroundStyle(Palette.muted)
                WebChat(page:page).discover(page,in:lib).frame(maxWidth:.infinity,maxHeight:.infinity).clipShape(RoundedRectangle(cornerRadius:12))
            } else {
                Spacer()
                Text(job.route == .grok && job.route.deepLink(job.context) != nil ? "Check the draft in Grok Bot. If it’s empty, paste the copied prompt." : "Paste the copied prompt in "+job.route.name+".").font(.title3)
                Text("Send it there, then copy the answer and return here.").foregroundStyle(.secondary)
                ScrollView{Text(job.context).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)}.padding(14).background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:12))
            }
            VStack(alignment:.leading,spacing:8){
                ZStack(alignment:.topLeading){
                    if job.reply.isEmpty {Text("Paste or review the reply here…").foregroundStyle(.secondary).padding(.leading,5).allowsHitTesting(false)}
                    TextEditor(text:reply).font(.body).frame(height:job.route.site==nil ? 120:58).scrollContentBackground(.hidden).accessibilityLabel("Reply to save")
                }
                HStack{
                    Button{if let value=NSPasteboard.general.string(forType:.string),value != job.context {reply.wrappedValue=value}
                        else {lib.error="Copy the answer from "+job.route.account+" first."}
                    }label:{Label("Paste reply",systemImage:"doc.on.clipboard")}.buttonStyle(.plain).foregroundStyle(Palette.muted)
                    Spacer()
                    Button("Save to thread"){lib.finish(id,job.reply)}.buttonStyle(.borderedProminent).disabled(job.reply.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            }.padding(13).background(Palette.editor,in:RoundedRectangle(cornerRadius:14))
        }.padding(.horizontal,18).padding(.bottom,16)
        .sheet(isPresented:$preview){VStack{ScrollView{Text(job.context).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)};Button("Done"){preview=false}}.padding(20).frame(width:530,height:360)}
    }
}
