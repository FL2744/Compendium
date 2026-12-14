import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct Config: Codable {
 var subject = "", count = 30, min_words = 500, max_words = 800
 var model = "gpt-6-luna", guidance = "", domains: [String] = []
 var provider: String? = "OpenAI"
 func forNativeApp() -> Config {
  var value = self
  if value.provider == "VT ARC" { value.model = "gpt-6-luna" }
  value.provider = "OpenAI"
  return value
 }
}
struct Source: Codable, Identifiable { var id: Int; var url: String; var title: String }
struct Entry: Codable, Identifiable {
 var id: String; var title: String; var category: String; var scope: String
 var status: String; var body: String; var summary: String; var sources: [Source]; var error: String
}
struct Snapshot: Codable { var path: String; var config: Config; var items: [Entry]; var preface: String }
@MainActor final class Workspace: ObservableObject {
 @Published var config = Config()
 @Published var items: [Entry] = []
 @Published var path = ""
 @Published var section = "Project"
 let provider = "OpenAI"
 @Published var key = ""
 @Published var models: [String] = []
 @Published var selectedID: String?
 @Published var articleText = ""
 @Published var summary = ""
 @Published var preface = ""
 @Published var title = ""
 @Published var category = ""
 @Published var scope = ""
 @Published var filter = ""
 @Published var domains = ""
 @Published var dirty = false
 @Published var busy = false
 @Published var error: String?
 @Published var status = "Open a project or start a new reference work."
 @Published var log = ""
 @Published var appearance = "Light"
 @Published var batch = 5
 @Published var allRemaining = false
 @Published var retrySkipped = false
 @Published var edition = "web"
 @Published var outputFormat = "html"
 @Published var completeExport = false
 @Published var researchCitations = false
 @Published var citationLimit = 20
 var savedPreface = ""
 var stopRequested = false
 var process: Process?, operation = UUID()
 let credentials = CredentialStore()
 var selected: Entry? { items.first { $0.id == selectedID } }
 var ready: Int { items.filter { $0.status == "Ready" }.count }
 var visible: [Entry] { items.filter { filter.isEmpty || ($0.title+" "+$0.category+" "+$0.status).localizedCaseInsensitiveContains(filter) } }
 init() { if let previous = UserDefaults.standard.string(forKey: "lastProject"), FileManager.default.fileExists(atPath: previous+"/config.json") { path=previous; reload() } }
 func confirm(_ heading: String, _ message: String) -> Bool {
  let a=NSAlert();a.messageText=heading;a.informativeText=message;a.addButton(withTitle:"Continue");a.addButton(withTitle:"Cancel");return a.runModal() == .alertFirstButtonReturn
 }
 func canLeave() -> Bool { !dirty || confirm("Discard unsaved editor changes?", "Save the article or preface first to keep your edits.") }
 func choose(_ entry: Entry) {
  guard !busy, canLeave() else { return }
  selectedID=entry.id;articleText=entry.body;summary=entry.summary;title=entry.title;category=entry.category;scope=entry.scope;dirty=false
 }
 func switchSection(_ value: String) { guard canLeave() else { return }; if section == "Preface" {preface=savedPreface};dirty=false;section=value;if let e=selected { choose(e) } }
 func openProject() {
  guard !busy,canLeave() else { return };let p=NSOpenPanel();p.canChooseDirectories=true;p.canChooseFiles=false;p.message="Choose a Compendium project folder containing config.json."
  if p.runModal() == .OK, let u=p.url { path=u.path;dirty=false;reload() }
 }
 func newProject() {
  guard !busy,canLeave() else { return };path="";items=[];selectedID=nil;config=Config();config.provider=provider;domains="";preface="";dirty=false;section="Project"
 }
 func createProject() {
  guard !config.subject.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { error="Enter a subject first.";return }
  let p=NSSavePanel();p.title="Create project folder";p.nameFieldStringValue="Compendium project";p.canCreateDirectories=true
  if p.runModal() == .OK,let u=p.url { path=u.path
   var args=["init","--subject",config.subject,"--count",String(config.count),"--min-words",String(config.min_words),"--max-words",String(config.max_words),"--model",config.model,"--guidance",config.guidance]
   let list=domainList();if !list.isEmpty { args += ["--domains"]+list }
   run(["action":"command","args":args])
  }
 }
 func domainList() -> [String] { domains.split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init) }
 func reload() { guard !path.isEmpty else { return };run(["action":"load"]) }
 func saveSettings(after: (() -> Void)? = nil) {
  config.domains=domainList();config.provider=provider
  guard let data=try? JSONEncoder().encode(config),let value=try? JSONSerialization.jsonObject(with:data) else{return}
  run(["action":"save_settings","config":value],after:after)
 }
 func generate(_ command: String, selectedOnly: Bool = false) {
  guard canLeave() else{return}
  guard !key.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else {error="Enter or load your \(provider) API key in Connection.";section="Connection";return}
  let args=GenerationRequest.arguments(command:command,batch:batch,allRemaining:allRemaining,retrySkipped:retrySkipped,entry:selectedOnly ? selectedID:nil)
  dirty=false;saveSettings { [weak self] in self?.run(["action":"command","args":args]) }
 }
 func addEntry() {
  run(["action":"command","args":["add","--title",title,"--category",category,"--scope",scope]])
 }
 func saveIdea() { guard let id=selectedID else{return};run(["action":"edit_idea","id":id,"title":title,"category":category,"scope":scope]) }
 func saveArticle() { guard let id=selectedID else{return};run(["action":"save_article","id":id,"body":articleText,"summary":summary]) }
 func savePreface() { run(["action":"save_preface","text":preface]) }
 func export() {
  guard canLeave() else{return}
  if researchCitations && edition == "chicago" && key.isEmpty {error="Load a key for reference research, or turn research off.";return}
  let p=NSSavePanel();p.nameFieldStringValue="compendium-\(edition).\(outputFormat)";p.allowedContentTypes=[UTType(filenameExtension:outputFormat) ?? .data]
  if p.runModal() == .OK,let u=p.url {
   var args=["export","--output",u.path,"--format",outputFormat,"--edition",edition,completeExport ? "--complete":"--partial"]
   if !researchCitations {args.append("--offline-citations")} else {args += ["--citation-limit",String(citationLimit)]}
   saveSettings { [weak self] in self?.run(["action":"command","args":args]) }
  }
 }
 func loadGuidance() {
  let p=NSOpenPanel();p.allowedContentTypes=[.plainText];if p.runModal() == .OK,let u=p.url { do{config.guidance=try String(contentsOf:u,encoding:.utf8)}catch{self.error=error.localizedDescription} }
 }
 func saveKey() { do {try credentials.save(key.trimmingCharacters(in:.whitespacesAndNewlines),provider:provider);status="Key saved to ~/.compendium-credentials.json"}catch{self.error=error.localizedDescription} }
 func loadKey() { do {key=try credentials.load(provider:provider) ?? "";status=key.isEmpty ? "No saved key for \(provider).":"Key loaded."}catch{self.error=error.localizedDescription} }
 func forgetKey() {do {try credentials.remove(provider:provider);key="";status="Saved key removed."}catch{self.error=error.localizedDescription} }
 func stop() { stopRequested=true;process?.terminate();status="Stopping… Completed work is retained." }
 func revealProject() { if !path.isEmpty {NSWorkspace.shared.open(URL(fileURLWithPath:path))} }
 func apply(_ value: [String:Any]) {
  if let list=value["models"] as? [String] {models=list;status="Loaded \(list.count) models.";return}
  guard let data=try? JSONSerialization.data(withJSONObject:value),let snap=try? JSONDecoder().decode(Snapshot.self,from:data) else{return}
  path=snap.path;config=snap.config.forNativeApp();items=snap.items;preface=snap.preface;savedPreface=snap.preface;domains=config.domains.joined(separator:", ");dirty=false
  // Older ARC projects retain their content and use OpenAI for future generation.
  UserDefaults.standard.set(path,forKey:"lastProject")
  if let e=selected ?? items.first {choose(e)}
  status="\(ready) of \(config.count) articles ready · \(items.count) planned"
 }
 func run(_ values:[String:Any],after:(() -> Void)?=nil) {
  guard !busy else{return};var request=values;request["path"]=path;request["key"]=key;request["provider"]=provider
  let job=Process(), input=Pipe(),output=Pipe();let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
  let bundled=Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/engine/compendium-engine")
  job.executableURL=FileManager.default.isExecutableFile(atPath:bundled.path) ? bundled:root.appendingPathComponent(".venv/bin/python")
  if job.executableURL != bundled {job.arguments=[root.appendingPathComponent("engine/bridge.py").path]}
  job.standardInput=input;job.standardOutput=output;job.standardError=FileHandle.nullDevice
  let token=UUID();operation=token;stopRequested=false
  do {
   let data=try JSONSerialization.data(withJSONObject:request)+Data([10]);try job.run();process=job;busy=true;status="Working…"
   DispatchQueue.global().async {try? input.fileHandleForWriting.write(contentsOf:data);try? input.fileHandleForWriting.close()}
   DispatchQueue.global(qos:.userInitiated).async { [weak self] in
    var buffer=Data(),result:[String:Any]?,failure:String?
    while true {
     let chunk=output.fileHandleForReading.availableData;if chunk.isEmpty{break};buffer.append(chunk)
     while let i=buffer.firstIndex(of:10) {
      let line=buffer[..<i];buffer.removeSubrange(...i)
      guard let event=(try? JSONSerialization.jsonObject(with:line)) as? [String:Any] else{continue}
      if event["type"] as? String == "result" {result=event}
      if event["type"] as? String == "error" {failure=event["message"] as? String}
      if let msg=event["message"] as? String {DispatchQueue.main.async {guard let self,self.operation==token else{return};self.log += msg+"\n";if self.log.count>100000{self.log=String(self.log.suffix(100000))};self.status=msg}}
     }
    }
    job.waitUntilExit();let finalResult=result,finalFailure=failure
    DispatchQueue.main.async {
     guard let self,self.operation==token else{return};self.busy=false;self.process=nil
     if let message=finalFailure {self.error=message;self.status="Operation stopped. Saved work is retained."}
     else if let value=finalResult {self.apply(value);after?()}
     else if self.stopRequested {self.stopRequested=false;self.status="Stopped. Completed work is retained.";if !self.path.isEmpty {self.reload()} }
     else {self.error="The Python engine exited unexpectedly. Reopen the project to recover saved work.";self.status="Engine exited without a result."}
    }
   }
  }catch{self.error=error.localizedDescription;busy=false}
 }
}

enum GenerationRequest {
 static func arguments(command: String, batch: Int, allRemaining: Bool, retrySkipped: Bool, entry: String? = nil) -> [String] {
  var args = [command]
  if command == "generate" || command == "build" {
   if let entry { args += ["--entry", entry] }
   else if !allRemaining { args += ["--limit", String(batch)] }
   if retrySkipped { args.append("--retry-skipped") }
  }
  return args
 }
}
