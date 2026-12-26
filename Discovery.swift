import SwiftUI
import WebKit

extension ChatPage {
    // Runs in WebKit's isolated client world. Only model labels and state codes leave the page.
    static let discoveryScript = #"""
    if (location.origin !== "https://"+host || window !== window.top) return {state:"wait"};
    const state = globalThis.__tlModels ??= {attempts:0, done:false, next:0};
    const outside = 'article,[contenteditable=true],[data-message-author-role],pre,code,[role=log]';
    const visible = e => !!e && e.getClientRects().length>0 && getComputedStyle(e).visibility!=="hidden" && !e.closest('[hidden],[aria-hidden=true],[inert]');
    const all = (s,root=document) => Array.from(root.querySelectorAll(s)).filter(visible);
    const ui = s => all(s).filter(e=>!e.closest(outside));
    const blocked = '[disabled],[aria-disabled=true],[data-disabled]:not([data-disabled=false]),[data-locked=true],a[href]';
    const popup = '[role=menu],[role=listbox],[data-radix-menu-content],.cdk-overlay-pane';
    const auth = ui('button,a,[role=button]').some(e=>/^(log in|sign in|sign up|create account|登录|登入)$/i.test((e.getAttribute('aria-label')||e.innerText||'').trim()));
    if(auth || all('input[type=password],input[autocomplete=one-time-code]').length){
        state.done=false;state.attempts=0;state.next=0;state.last=null;return {state:"login"};
    }
    const account = ui('[data-testid*="profile" i],[data-testid*="account-menu" i],[data-testid="user-menu-button"],[data-test-id*="account" i],[aria-label*="Google Account" i],[aria-label*="profile" i],[aria-label*="account menu" i],[aria-label*="user menu" i],[aria-label*="settings menu" i],a[href*="accounts.google.com/SignOutOptions"],button[data-testid="user-settings-button"],[data-testid="new-chat-button"],[data-testid="create-new-chat-button"],a[href^="/chat/"],a[href^="/c/"]').length;
    const composer=all('#prompt-textarea,rich-textarea [contenteditable=true],div.ProseMirror[contenteditable=true],[contenteditable=true][role=textbox],textarea[placeholder]').length;
    if(!account || !composer) return {state:"wait"};
    const known = host==="chatgpt.com" ? /^(?:chatgpt\s+)?(?:gpt[- ]?\d|o\d|instant\b|fast\b|thinking\b|pro\b|auto$|standard$|reasoning\b)/i :
      host==="claude.ai" ? /^(?:claude\s+)?(?:opus|sonnet|haiku|fable|auto)\b/i :
      /^(?:gemini\s+)?(?:\d|helium|neon|carbon|hydrogen|auto$|fast\b|thinking\b|pro\b|flash\b)/i;
    const triggers = ui('button,[role=button]').filter(e=>{
        if(e.closest(popup+','+blocked+', [role=dialog]') || e.type==='submit' && e.form) return false;
        const key=e.getAttribute('data-testid')||e.getAttribute('data-test-id')||'';
        const name=(e.getAttribute('aria-label')||e.innerText||'').trim();
        return /^(?:model-switcher-dropdown-button|model-switcher|model-picker|model-selector|model-selector-button|model-selector-dropdown|model-selector-dropdown-button|model-picker-button|bard-mode-menu-button|model-switcher-button|model-menu-button)$/i.test(key) ||
            /^(choose model|select model|switch model|open model|model selector|change model|choose a model|select a model|open mode picker)\b/i.test(name) ||
            (e.matches('[aria-haspopup=menu],[aria-haspopup=listbox]') && known.test(name) && !/^(standard|auto|fast|thinking|pro)$/i.test(name));
    });
    if(triggers.length!==1) return {state:"picker"};
    const trigger=triggers[0];
    const associated=()=>{
        const id=trigger.getAttribute('aria-controls')||trigger.getAttribute('aria-owns');
        const root=id && document.getElementById(id);
        if(visible(root) && !root.closest(outside) && root.matches(popup+', [role=dialog]'))return root;
        const roots=ui(popup).filter(e=>!e.parentElement?.closest(popup));
        if(trigger.id){
            const owned=roots.filter(e=>e.getAttribute('aria-labelledby')===trigger.id);
            if(owned.length===1)return owned[0];
        }
        return roots.length===1 && (opened || trigger.getAttribute('aria-expanded')==='true') ? roots[0]:null;
    };
    let opened=false;
    const wasOpen=associated();
    if(!wasOpen && state.done)return {state:"done"};
    if(!wasOpen && (state.attempts>=3 || Date.now()<state.next))return {state:"picker"};
    if(!wasOpen && (ui(popup+',[role=dialog]').length || trigger.getAttribute("aria-expanded")==="true" || document.activeElement?.matches("input:not(:placeholder-shown),textarea:not(:placeholder-shown)"))) return {state:"wait"};
    if(!wasOpen && !allowOpen)return {state:"wait"};
    let touched=false;
    const mark=e=>{if(e.isTrusted)touched=true};
    if(!wasOpen){
        state.attempts++;state.next=Date.now()+5000;
        for(const event of ['pointerdown','keydown']) document.addEventListener(event,mark,true);
        opened=true;trigger.click();
    }
    let root, previous="", stable=0, expanded=null;
    const entered=location.href;
    const enabled=e=>!e.closest(blocked) && !e.querySelector('[data-icon*=lock i],[aria-label*=locked i],[class*=lock-icon i],[data-testid*=lock i],.mat-icon[fonticon=lock]');
    const childMenu=e=>document.getElementById(e.getAttribute('aria-controls')||'');
    const disclosure=e=>e.matches('[aria-haspopup=menu],[aria-haspopup=listbox]') && e.hasAttribute('aria-controls') && enabled(e) && /^(?:more models|legacy models|other models|show more models)$/i.test(e.innerText.trim());
    try {
        for(let n=0;n<16;n++){
            await new Promise(resolve=>setTimeout(resolve,125));
            if(location.href!==entered || !trigger.isConnected || location.origin!=="https://"+host || touched)return {state:"wait"};
            root=associated();
            if(!root || root.querySelector('[aria-busy=true],[role=progressbar]')) continue;
            const choices='[role=menuitem],[role=menuitemradio],[role=option],[role=radio],[role=menuitemcheckbox],button,[data-testid^="model-switcher-"]';
            const rows=all(choices,root);
            const more=rows.filter(disclosure);
            if(opened && !expanded && more.length===1 && more[0].getAttribute('aria-expanded')==='false' && n<7){
                expanded=more[0];expanded.click();stable=0;continue;
            }
            for(const item of more){
                const child=childMenu(item);
                if(visible(child) && child.matches(popup) && !child.closest(outside))rows.push(...all(choices,child));
            }
            const names=[];
            for(const row of rows){
                if(!enabled(row) || row.matches('[aria-haspopup=menu],[aria-haspopup=listbox]'))continue;
                const text=(row.innerText||'')+"\n"+(row.getAttribute('aria-label')||'');
                if(/upgrade|unavailable|locked|limit reached|subscribe|coming soon|requires plan|not available|try for free|buy credits|sign in|^lock$|升级|已锁定/im.test(text))continue;
                const lines=text.split(/\n/).map(x=>x.trim().replace(/\s+/g,' ')).filter(x=>x.length && x.length<=80);
                const id=row.getAttribute('data-testid')||row.getAttribute('data-test-id')||'';
                const exact=lines.find(x=>known.test(x));
                const explicit=/^(model-(option|item|switcher-)|bard-mode-option)/i.test(id);
                const name=exact || (explicit && lines[0]);
                if(name && !/^(more|manage|configure|settings|customize|legacy models|other models|thinking level)\b/i.test(name) && !names.includes(name))names.push(name);
            }
            const key=JSON.stringify(names);
            stable=key===previous ? stable+1 : 0; previous=key;
            if(names.length && stable>=3 && (!expanded || visible(childMenu(expanded)) || n>=12)){
                state.done=true;
                if(state.last===key)return {state:"done"};
                state.last=key;
                return {state:"models",names};
            }
        }
        return {state:"picker"};
    }finally{
        if(opened){
            for(const event of ['pointerdown','keydown']) document.removeEventListener(event,mark,true);
            if(!touched && expanded?.isConnected && expanded.getAttribute('aria-expanded')==='true')expanded.click();
            if(!touched && trigger.isConnected && associated() && trigger.getAttribute('aria-expanded')!=="false")trigger.click();
        }
    }
    """#

    func monitor(_ library:Library) async {
        guard let origin=route.site?.host else{return}
        while !Task.isCancelled {
            try? await Task.sleep(for:.milliseconds(1100))
            guard !Task.isCancelled else{return}
            guard !view.isLoading,view.window?.isKeyWindow==true,view.url?.host==origin,view.url?.scheme=="https",!reading else{continue}
            let generation=navigationID
            let initialURL=view.url
            reading=true
            let data=try? await view.callAsyncJavaScript(Self.discoveryScript,arguments:["host":origin,"allowOpen":true],in:nil,contentWorld:.defaultClient)
            reading=false
            guard !Task.isCancelled,view.url==initialURL,generation==navigationID,view.window?.isKeyWindow==true,
                  let result=data as? [String:Any],let code=result["state"] as? String else{continue}
            switch code {
            case "models":
                let names=ModelList.unique(result["names"] as? [String] ?? [])
                guard !names.isEmpty else{continue}
                library.update(route){$0.scanned=names;$0.lastScan=Date()}
                detection="Detected \(names.count) model choices"
            case "login": if detection != "Sign in here to detect models" {detection="Sign in here to detect models"}
            case "picker": if detection != "Open the model menu to help detection" {detection="Open the model menu to help detection"}
            case "wait": if detection.isEmpty {detection="Waiting for the signed-in chat page"}
            default:break
            }
        }
    }
}

extension View {
    func discover(_ page:ChatPage,in library:Library,enabled:Bool=true)->some View {
        task(id:enabled){if enabled {await page.monitor(library)}}
    }
}
