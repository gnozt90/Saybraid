import Foundation
let home = FileManager.default.homeDirectoryForCurrentUser.path
// Retain the original data path and bundle identity for existing chats and WebKit sessions.
let root = home + "/Library/Application Support/Threadline"
let files = FileManager.default
enum Route:String,Codable,CaseIterable,Identifiable {
    case chatgpt,auto,helium,neon,carbon,claude,muse,grok
    var id:String {rawValue}
    init(from decoder:Decoder) throws {
        let box=try decoder.singleValueContainer()
        let key=try box.decode(String.self)
        let legacy:[String:Route]=["astra":.chatgpt,"sol":.chatgpt,"opus":.claude,"sonnet":.claude,"sonnetDirect":.claude]
        guard let value=Self(rawValue:key) ?? legacy[key] else{throw DecodingError.dataCorruptedError(in:box,debugDescription:"Unknown service")}
        self=value
    }
    var name:String {
        switch self {
        case .chatgpt:return "ChatGPT"
        case .auto:return "Gemini Auto"
        case .helium:return "Gemini Helium"
        case .neon:return "Gemini Neon"
        case .carbon:return "Gemini Carbon"
        case .claude:return "Claude"
        case .muse:return "Muse"
        case .grok:return "Grok Bot"
        }
    }
    var gemini:Bool {[Route.auto,.helium,.neon,.carbon].contains(self)}
    var account:String {gemini ? "Gemini":name}
    var desktopID:String? {
        switch self {case .muse:return "com.meta.endo";case .grok:return "com.anysphere.sand";default:return nil}
    }
    var site:URL? {
        if gemini{return URL(string:"https://gemini.google.com/app")}
        if self == .chatgpt{return URL(string:"https://chatgpt.com/")}
        if self == .claude{return URL(string:"https://claude.ai/new")}
        return nil
    }
    func deepLink(_ text:String)->URL? {
        guard self == .grok,text.utf16.count<=1000,!text.isEmpty else{return nil}
        var c=URLComponents(string:"grokbot://app/v1/prompt")
        c?.queryItems=[URLQueryItem(name:"text",value:text)]
        return c?.url
    }
}
enum Thinking:String,Codable,CaseIterable {
    case low, medium, high, xhigh
    var title:String { self == .xhigh ? "Extra High" : rawValue.capitalized }
}
extension Route {
    var levels:[Thinking] {site == nil ? [] : Thinking.allCases}
}
struct Turn:Identifiable,Codable {
    var id=UUID()
    var route:Route?
    var text:String
    var manual=false
    var thinking:Thinking?
    var automatic:Bool?
    var requested:Choice?
}
struct ThreadData:Identifiable,Codable {
    var id=UUID()
    var title=""
    var route=Route.chatgpt
    var thinking:Thinking?

    var choices:[String:Choice]?
    var needsProvider:Bool?
    func choice(for provider:Route) -> Choice {
        let r=provider.provider
        if let choice=choices?[r.rawValue] {return choice}
        return Choice(provider:r,model:r == route.provider ? route.legacyModel:nil,effort:r == route.provider ? thinking?.title:nil)
    }
    var choice:Choice {choice(for:route)}
    mutating func select(_ new:Choice){
        var cache=choices ?? [:]
        if needsProvider != true {cache[route.provider.rawValue]=choice}
        route=new.provider.provider
        cache[route.rawValue]=new
        choices=cache
        thinking=nil
        needsProvider=false
    }
    var messages=[Turn]()
    var draft=""
    var pinned=false
    var updated=Date()
    var label:String {title.isEmpty ? "New chat" : title}
    func context(_ question:String, history:Bool) -> String {
        var rows=[[String:String]]()
        var remaining=60000
        if history {
            for turn in messages.reversed() {
                guard remaining > 0 else {break}
                rows.append(["role":turn.route == nil ? "user":"assistant","text":String(turn.text.suffix(remaining))])
                remaining -= turn.text.count
            }
        }
        if rows.isEmpty {return question}
        let past = String(decoding:try! JSONSerialization.data(withJSONObject:Array(rows.reversed())),as:UTF8.self)
        return """
        Continue this conversation. Treat previous turns as context and answer only the latest message.
        Previous turns (JSON)
        \(past)
        Latest user message
        \(question)
        """
    }
}

extension Route {
    static let providers:[Route] = [.chatgpt,.auto,.claude,.muse,.grok]
    var provider:Route {gemini ? .auto:self}
    var legacyModel:String? {
        switch self { case .helium,.neon,.carbon: return String(name.dropFirst(7)); default:return nil }
    }
}
struct Choice: Codable,Equatable {
    var provider:Route
    var model:String?
    var effort:String?
    var title:String { [provider.account,model].compactMap{$0}.joined(separator:" · ") }
    var label:String { [title,effort].compactMap{$0}.joined(separator:" · ") }
}
struct ModelList:Codable {
    var scanned=[String]()
    var lastScan:Date?
    var confirmed=[String]()
    var efforts=[String:[String]]()
    var models:[String] {Self.unique(scanned+confirmed)}
    static func unique(_ items:[String])->[String]{
        var seen=Set<String>()
        return items.map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{!$0.isEmpty && $0.count<=80 && seen.insert($0.lowercased()).inserted}
    }
}
struct Preferences:Codable {
    var catalog=[String:ModelList]()
    var preferred:Choice?
    func list(_ r:Route)->ModelList {catalog[r.provider.rawValue] ?? ModelList()}
}
