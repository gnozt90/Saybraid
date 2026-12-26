import SwiftUI
import WebKit
extension ChatPage {
    static let menuScript = #"""
    if(location.origin !== "https://"+host) return [];
    const visible=e=>e.getClientRects().length && getComputedStyle(e).visibility!=="hidden" && !e.closest('[disabled],[aria-disabled=true],[aria-hidden=true],a[href]') && !e.querySelector('[data-icon*=lock], [aria-label*=locked i], [class*=lock-icon], [data-testid*=lock]');
    const selector='[role=menuitem],[role=menuitemradio],[role=option],[role=radio],[role=menuitemcheckbox],button';
    const options=()=>Array.from(document.querySelectorAll(selector)).filter(e=>visible(e) && e.closest('[role=menu],[role=listbox],[role=radiogroup],.cdk-overlay-pane,[data-radix-menu-content]'));
    const modelName=host==="chatgpt.com" ? /^(?:chatgpt\s+)?(?:gpt[- ]?\d|o\d|instant\b|fast\b|thinking$|pro\b|auto$|standard$|reasoning\b)/i :
      host==="claude.ai" ? /^(?:claude\s+)?(?:opus|sonnet|haiku|fable|auto)\b/i :
      /^(?:gemini\s+)?(?:\d|helium|neon|carbon|hydrogen|auto|fast|thinking$|pro\b|flash\b)/i;
    const effortName=/^(?:minimal|low|medium|high|extra high|very high|light|standard|extended|heavy|max|deep|quick|normal|balanced|extended thinking|adaptive|off|on)$/i;
    function read(){
      return options().flatMap(e=>{
        if(/upgrade|unavailable|locked|limit reached|subscribe|coming soon|requires plan|not available|try for free|buy credits|sign in/i.test(e.innerText+" "+e.getAttribute('aria-label'))) return [];
        const lines=e.innerText.split(/\n/).map(s=>s.trim().replace(/\s+/g,' ')).filter(s=>s.length>0 && s.length<=80);
        const name=lines.find(s=>(kind==="model"?modelName:effortName).test(s));
        return name ? [{name,e}]:[];
      });
    }
    let rows=read();
    if(!rows.length && allowOpen){
      const buttons=Array.from(document.querySelectorAll('button,[role=button]')).filter(e=>visible(e)&&!e.closest('[role=menu],article,[contenteditable=true]'));
      const target=buttons.find(e=>{
        const key=e.getAttribute('data-testid')||e.getAttribute('data-test-id')||'';
        const desc=e.getAttribute('aria-label')||e.innerText.trim();
        if(kind==="level")return /^(thinking level|thinking effort|reasoning effort|effort)(\s|$)/i.test(desc);
        return /model-switcher|model-picker|bard-mode-menu-button|model-selector/i.test(key) ||
          /^(choose model|select model|switch model|open model|model selector)/i.test(desc) ||
          (e.hasAttribute("aria-haspopup") && modelName.test(desc));
      });
      if(target){target.click();await new Promise(done=>setTimeout(done,450));rows=read();}
    }
    if(!wanted) return [...new Set(rows.map(x=>x.name))];
    const matches=rows.filter(x=>x.name.toLowerCase()===wanted.toLowerCase());
    if(matches.length!==1)return [];
    matches[0].e.click();
    return [matches[0].name];
    """#
    func readMenu(_ kind:String,wanted:String="",completion:@escaping([String])->Void){
        guard let host=route.site?.host,view.url?.host==host else{status="Sign in and open the chat page first.";return}
        guard !reading else{status="Checking the menu. Try again in a moment.";return}
        reading=true
        let generation=navigationID
        view.callAsyncJavaScript(Self.menuScript,arguments:["host":host,"kind":kind,"wanted":wanted,"allowOpen":true],in:nil,in:.defaultClient){[weak self] result in
            self?.reading=false
            guard self?.navigationID==generation else{return}
            guard case .success(let raw)=result,let names=raw as? [String],!names.isEmpty else{
                self?.status="No matching enabled choice found. Open the menu on the site and try again, or select it there.";return
            }
            self?.status=wanted.isEmpty ? "Review the detected choices before saving." : "Check the selection in the chat page before sending."
            completion(names)
        }
    }
}

struct ManageModels:View {
    let route:Route
    @EnvironmentObject var lib:Library
    @Environment(\.dismiss) var dismiss
    @StateObject var page:ChatPage
    @State var entry=""
    @State var model=""
    @State var levelMode=false
    @State var found=[String]()
    @State var checked=Set<String>()
    init(route:Route){self.route=route;_page=StateObject(wrappedValue:ChatPage(route))}
    var list:ModelList {lib.prefs.list(route)}
    var saved:[String] {levelMode ? list.efforts[model] ?? [] : list.models}
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            HStack{
                Text(route.account).font(.title2.bold())
                Text(page.host).foregroundStyle(.secondary)
                Spacer()
                Button("Open in browser"){lib.openExternal(route)}
                Button("Done"){dismiss()}.keyboardShortcut(.cancelAction)
            }
            HStack(spacing:16){
                WebChat(page:page).discover(page,in:lib,enabled:!levelMode).clipShape(RoundedRectangle(cornerRadius:10))
                VStack(alignment:.leading,spacing:12){
                    Picker("Read",selection:$levelMode){Text("Models").tag(false);Text("Thinking").tag(true)}.pickerStyle(.segmented).labelsHidden()
                    if levelMode {
                        Picker("For",selection:$model){
                            Text("Service default").tag("")
                            ForEach(list.models,id:\.self){Text($0).tag($0)}
                        }
                    }
                    Text(levelMode ? "Select the same model on the site, then open its thinking menu." : "Sign in here. Saybraid automatically saves enabled choices it recognizes in the model menu.").fixedSize(horizontal:false,vertical:true)
                    if !levelMode {
                        Text(page.detection.isEmpty ? "Checking for models…" : page.detection).font(.caption).foregroundStyle(.secondary)
                    }
                    Button(levelMode ? "Read thinking menu" : "Check menu manually"){
                        found=[];checked=[]
                        let wasLevel=levelMode,wasModel=model
                        page.readMenu(levelMode ? "level":"model"){names in
                            guard wasLevel==levelMode,wasModel==model else{return}
                            found=names;checked=Set(names)
                        }
                    }
                    Text(page.status).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    ScrollView{
                        VStack(alignment:.leading,spacing:8){
                            if !found.isEmpty {
                                ForEach(found,id:\.self){name in
                                    Toggle(name,isOn:Binding(get:{checked.contains(name)},set:{on in if on{checked.insert(name)}else{checked.remove(name)}}))
                                }
                                Button("Save checked choices"){store(found.filter{checked.contains($0)},scan:true);found=[];checked=[]}.disabled(checked.isEmpty)
                                Divider()
                            }
                            Text("Saved choices").font(.headline)
                            ForEach(saved,id:\.self){name in
                                HStack{Text(name);Spacer();if !levelMode && list.scanned.contains(name){Image(systemName:"checkmark.circle").help("Detected in the model menu")};Button{remove(name)}label:{Image(systemName:"minus.circle")}.buttonStyle(.plain).help("Remove choice")}
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                    TextField("Exact label from your account",text:$entry)
                    Button("Add confirmed choice"){store([entry],scan:false);entry=""}.disabled(ModelList.unique([entry]).isEmpty)
                    Text("Saved choices can become outdated. Check them again after a plan change.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }.frame(width:240)
            }
        }.padding(20).frame(width:850,height:570)
        .onChange(of:levelMode){found=[];checked=[];entry="";page.status=""}
        .onChange(of:model){found=[];checked=[];entry=""}
    }
    func store(_ names:[String],scan:Bool){
        lib.update(route){l in
            if levelMode {l.efforts[model]=ModelList.unique((l.efforts[model] ?? [])+names)}
            else if scan {l.scanned=ModelList.unique(names);l.lastScan=Date()}
            else {l.confirmed=ModelList.unique(l.confirmed+names)}
        }
    }
    func remove(_ name:String){
        lib.update(route){l in
            if levelMode {l.efforts[model]?.removeAll{$0==name}}
            else{l.confirmed.removeAll{$0==name};l.scanned.removeAll{$0==name};l.efforts[name]=nil}
        }
        if model==name && !levelMode {model=""}
    }
}
