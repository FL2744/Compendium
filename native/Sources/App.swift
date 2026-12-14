import SwiftUI
import AppKit

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
 weak var workspace: Workspace?
 func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
  guard let s=workspace else{return .terminateNow}
  if s.busy && !s.confirm("Stop and quit?","Completed articles remain saved. An in-flight request may need to be repeated."){return .terminateCancel}
  if !s.canLeave(){return .terminateCancel};s.stop();return .terminateNow
 }
 func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
}
@main struct CompendiumApp: App {
 @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
 @StateObject var s=Workspace()
 var body:some Scene {
  Window("Compendium — Research workspace",id:"main") {
   MainView().environmentObject(s).frame(minWidth:1120,minHeight:760).preferredColorScheme(s.appearance == "Dark" ? .dark:.light)
    .onAppear{delegate.workspace=s;NSApp.setActivationPolicy(.regular);NSApp.activate(ignoringOtherApps:true)}
  }.defaultSize(width:1400,height:920).commands {
   CommandGroup(replacing:.newItem){Button("New project"){s.newProject()}.keyboardShortcut("n").disabled(s.busy);Button("Open project…"){s.openProject()}.keyboardShortcut("o").disabled(s.busy)}
   CommandGroup(replacing:.saveItem){Button("Save editor changes"){if s.section == "Preface"{s.savePreface()}else if s.selected?.status == "Ready"{s.saveArticle()}else if s.selectedID != nil{s.saveIdea()}else{s.addEntry()}}.keyboardShortcut("s").disabled(s.busy || !s.dirty)}
  }
 }
}
struct Caption:View{var title:String;var body:some View{Text(title.uppercased()).font(.system(size:10,weight:.semibold,design:.monospaced)).tracking(1.3)}}
struct Panel<Content:View>:View{var title:String;@ViewBuilder var content:Content;var body:some View{GroupBox{VStack(alignment:.leading,spacing:13){Caption(title:title);content}.padding(10).frame(maxWidth:.infinity,alignment:.leading)}}}
struct Field:View{var title:String;@Binding var value:String;var body:some View{HStack{Text(title).foregroundStyle(.secondary).frame(width:125,alignment:.leading);TextField(title,text:$value).textFieldStyle(.roundedBorder)}}}
struct Primary:ButtonStyle{func makeBody(configuration:Configuration)->some View{configuration.label.padding(.horizontal,14).padding(.vertical,9).foregroundStyle(.white).background(Color(red:0.06,green:0.11,blue:0.19),in:RoundedRectangle(cornerRadius:6)).opacity(configuration.isPressed ? 0.65:1)}}
struct MainView:View {
 @EnvironmentObject var s:Workspace
 let sections=["Project","Connection","Articles","Preface","Export","Activity"]
 var body:some View {
  VStack(spacing:0){
   HStack(alignment:.center,spacing:18){
    VStack(alignment:.leading,spacing:5){HStack(alignment:.firstTextBaseline,spacing:12){Text("Compendium").font(.system(size:48,weight:.black)).tracking(-2.5);Text("Research").font(.system(size:28,weight:.light))};Caption(title:"Research · Compose · Review · Publish")}
    Spacer();VStack(alignment:.trailing,spacing:10){Caption(title:s.provider);Text(s.status).font(.system(size:11,design:.monospaced)).lineLimit(2).frame(maxWidth:420,alignment:.trailing);Picker("Appearance",selection:$s.appearance){Text("Light").tag("Light");Text("Dark").tag("Dark")}.pickerStyle(.segmented).labelsHidden().frame(width:120)}
   }.padding(24);Divider()
   HStack(spacing:0){sidebar;Divider();VStack(alignment:.leading,spacing:18){
    HStack{ForEach(Array(sections.enumerated()),id:\.element){i,name in Button(String(format:"%02d",i+1)+"  "+name){s.switchSection(name)}.buttonStyle(.plain).font(.system(size:12,weight:s.section==name ? .semibold:.regular)).padding(.vertical,9).frame(maxWidth:.infinity).background(s.section==name ? Color.primary.opacity(0.08):.clear,in:RoundedRectangle(cornerRadius:5))}}
    Group{switch s.section {case "Project":project;case "Connection":connection;case "Articles":articles;case "Preface":preface;case "Export":exports;default:activity}}.frame(maxWidth:.infinity,maxHeight:.infinity)
   }.padding(22)}
  }.alert("Compendium",isPresented:Binding(get:{s.error != nil},set:{if !$0{s.error=nil}})){Button("OK"){s.error=nil}}message:{Text(s.error ?? "")}
 }
 var sidebar:some View {
  VStack(alignment:.leading,spacing:18){Caption(title:"Current volume");Text(s.config.subject.isEmpty ? "A new reference work":s.config.subject).font(.title3.weight(.semibold)).lineLimit(4)
   Text(s.path.isEmpty ? "Choose a subject to begin.":URL(fileURLWithPath:s.path).lastPathComponent).font(.system(size:11,design:.monospaced)).foregroundStyle(.secondary)
   Button("Open project…",systemImage:"folder"){s.openProject()}.disabled(s.busy)
   Button("New project",systemImage:"plus"){s.newProject()}.disabled(s.busy)
   Button("Show project files",systemImage:"folder.badge.gearshape"){s.revealProject()}.disabled(s.path.isEmpty)
   Divider();Caption(title:"Progress");Text("\(s.ready)").font(.system(size:42,weight:.light,design:.serif));Text("of \(s.config.count) articles ready").foregroundStyle(.secondary)
   ProgressView(value:Double(s.ready),total:Double(max(1,s.config.count)))
   Text("\(s.items.count) planned · \(s.items.filter{$0.status=="Skipped"}.count) skipped").font(.caption).foregroundStyle(.secondary)
   Divider();Stepper("Batch: \(s.batch) articles",value:$s.batch,in:1...10000).disabled(s.busy)
   Toggle("Retry skipped entries",isOn:$s.retrySkipped).font(.caption).disabled(s.busy)
   if s.busy {Button("Stop after saved work",systemImage:"stop.fill"){s.stop()}.buttonStyle(Primary())}
   else {Button("Build / Resume",systemImage:"arrow.right"){s.generate("build")}.buttonStyle(Primary()).disabled(s.path.isEmpty)}
   Spacer();Text("PYTHON ENGINE\nLOCAL PROJECTS + RECOVERY").font(.system(size:9,design:.monospaced)).foregroundStyle(.secondary)
  }.padding(20).frame(width:230).frame(maxHeight:.infinity).buttonStyle(.plain)
 }
 var project:some View {
  ScrollView{VStack(alignment:.leading,spacing:18){Text("Give your subject a structure.").font(.title.weight(.semibold));Text("Set the scope, readership, and editorial guidance for a researched reference work.").foregroundStyle(.secondary)
   Panel(title:"Volume + scope"){
    Field(title:"Subject",value:$s.config.subject)
    HStack{Stepper("Target: \(s.config.count) entries",value:$s.config.count,in:1...10000);Spacer();Stepper("Minimum words: \(s.config.min_words)",value:$s.config.min_words,in:50...10000,step:50);Stepper("Maximum words: \(s.config.max_words)",value:$s.config.max_words,in:50...10000,step:50)}
    Field(title:"Source domains",value:$s.domains);Text("Optional comma-separated domains, such as si.edu, britannica.com. Article length is guidance.").font(.caption).foregroundStyle(.secondary)
   }
   Panel(title:"Editorial guidance"){
    Text("Specify the audience, coverage priorities, terminology, tone, and perspectives to include.").foregroundStyle(.secondary)
    NativeEditor(text:$s.config.guidance,size:15).frame(height:230).border(Color.secondary.opacity(0.2));Button("Load guidance from text file…"){s.loadGuidance()}
   }
   HStack{if s.path.isEmpty{Button("Create project folder…"){s.createProject()}.buttonStyle(Primary())}else{Button("Save project settings"){s.saveSettings()}.buttonStyle(Primary());Button("Generate remaining ideas"){s.generate("ideas")};Button("Review article plan"){s.switchSection("Articles")}}}
   Text("Existing articles are retained when settings change. Review them for consistency with revised guidance.").font(.caption).foregroundStyle(.secondary)
  }.disabled(s.busy)}
 }
 var connection:some View {
  ScrollView{VStack(alignment:.leading,spacing:18){Text("Your key. Your research.").font(.title.weight(.semibold))
   Panel(title:"API connection"){
    Picker("Provider",selection:Binding(get:{s.provider},set:{s.changeProvider($0)})){Text("OpenAI").tag("OpenAI");Text("Virginia Tech ARC").tag("VT ARC")}.pickerStyle(.segmented)
    SecureField("Personal API key",text:$s.key).textFieldStyle(.roundedBorder)
    HStack{Button("Load saved key"){s.loadKey()};Button("Save to dotfile"){s.saveKey()}.disabled(s.key.isEmpty);Button("Forget saved key"){s.forgetKey()}}
    Text("Optional plaintext storage in ~/.compendium-credentials.json, with owner-only permissions. Separate keys for each provider. No Keychain. Keys are excluded from projects.").font(.caption).foregroundStyle(.secondary)
   }
   Panel(title:"Model + research"){
    Field(title:"Model ID",value:$s.config.model)
    HStack{Button("Fetch available models"){s.run(["action":"models"])}.disabled(s.key.isEmpty);if !s.models.isEmpty{Picker("Available models",selection:$s.config.model){Text(s.config.model).tag(s.config.model);ForEach(s.models.filter{$0 != s.config.model},id:\.self){Text($0).tag($0)}}}}
    Text(s.provider=="OpenAI" ? "OpenAI uses the Responses API with hosted web search. Default: gpt-6-luna. Select a model with web search and structured-output support.":"ARC uses Chat Completions. Compendium searches public web services and retrieves readable pages separately, then supplies those sources to ARC. Search availability and source access can vary.").foregroundStyle(.secondary)
   }
   Panel(title:"Data flow"){Text("Generation sends your subject, guidance, sources, and drafts to the selected model provider. ARC research also sends search queries to public search services and fetches source websites. Local editing and ordinary exports need no API call.")}
  }.disabled(s.busy)}
 }
 var articles:some View {
  HSplitView{
   VStack(alignment:.leading,spacing:10){TextField("Filter articles, categories, status",text:$s.filter).textFieldStyle(.roundedBorder)
    ScrollView{LazyVStack(alignment:.leading,spacing:0){ForEach(s.visible){e in Button{ s.choose(e) }label:{VStack(alignment:.leading,spacing:5){Text(e.title).font(.system(size:13,weight:.semibold));Text(e.category).font(.caption).foregroundStyle(.secondary);Text(e.status.uppercased()).font(.system(size:9,design:.monospaced)).foregroundStyle(e.status=="Ready" ? .green:.secondary)}.padding(12).frame(maxWidth:.infinity,alignment:.leading).background(s.selectedID==e.id ? Color.primary.opacity(0.07):.clear)}.buttonStyle(.plain);Divider()}}}
    HStack{Button("Plan ideas"){s.generate("ideas")};Button("New entry"){if s.canLeave(){s.selectedID=nil;s.title="";s.category="";s.scope="";s.dirty=false}}}.disabled(s.busy || s.path.isEmpty)
   }.frame(minWidth:210,idealWidth:250,maxWidth:320)
   VStack(alignment:.leading,spacing:12){
    if let e=s.selected,e.status=="Ready" {
     HStack{VStack(alignment:.leading){Text(e.title).font(.title2.weight(.semibold));Text(e.category).foregroundStyle(.secondary)};Spacer();Button(s.dirty ? "Save changes •":"Save changes"){s.saveArticle()}.disabled(s.busy || !s.dirty)}
     Text("Keep paragraph source IDs at the end: [1, 2]. Editing preserves the evidence links.").font(.caption).foregroundStyle(.secondary)
     NativeEditor(text:Binding(get:{s.articleText},set:{s.articleText=$0;s.dirty=true}),size:16,editable:!s.busy).border(Color.secondary.opacity(0.2))
     Field(title:"Article synopsis",value:Binding(get:{s.summary},set:{s.summary=$0;s.dirty=true}))
     DisclosureGroup("Sources (\(e.sources.count))"){ScrollView{VStack(alignment:.leading,spacing:8){ForEach(e.sources){source in if let url=URL(string:source.url),["https","http"].contains(url.scheme ?? ""){Link("[\(source.id)] \(source.title)",destination:url).font(.caption)}}}}.frame(maxHeight:120)}
    } else {
     Text(s.selectedID == nil ? "Add an article":"Refine this entry").font(.title2.weight(.semibold));Field(title:"Title",value:Binding(get:{s.title},set:{s.title=$0;s.dirty=true}));Field(title:"Category",value:Binding(get:{s.category},set:{s.category=$0;s.dirty=true}));Caption(title:"Scope");NativeEditor(text:Binding(get:{s.scope},set:{s.scope=$0;s.dirty=true}),size:15,editable:!s.busy).frame(minHeight:150,maxHeight:260).border(Color.secondary.opacity(0.2))
     HStack{if s.selectedID == nil{Button("Add to plan"){s.addEntry()}.buttonStyle(Primary())}else{Button("Save idea"){s.saveIdea()};Button("Generate this article"){s.generate("generate",selectedOnly:true)}.buttonStyle(Primary())}}.disabled(s.busy || s.path.isEmpty)
     if let e=s.selected,!e.error.isEmpty{Text(e.error).font(.caption).foregroundStyle(.orange).textSelection(.enabled)}
     Spacer();Text("Completed articles appear here for editing and source inspection.").foregroundStyle(.secondary)
    }
   }.padding(.leading,15).frame(minWidth:500).disabled(s.path.isEmpty || s.busy)
  }
 }
 var preface:some View {
  VStack(alignment:.leading,spacing:14){Text("Connect the volume’s themes.").font(.title.weight(.semibold));Text("The generated preface synthesizes saved article summaries. Article changes make it stale until you regenerate or save an updated preface.").foregroundStyle(.secondary)
   HStack{Button("Generate / refresh preface"){s.generate("preface")}.disabled(s.busy || s.ready != s.config.count || s.path.isEmpty);Button("Save preface changes"){s.savePreface()}.disabled(s.busy || !s.dirty)}
   NativeEditor(text:Binding(get:{s.preface},set:{s.preface=$0;s.dirty=true}),size:17,editable:!s.busy).border(Color.secondary.opacity(0.2))
  }
 }
 var exports:some View {
  ScrollView{VStack(alignment:.leading,spacing:18){Text("One volume. Several editions.").font(.title.weight(.semibold));Panel(title:"Format + edition"){
    Picker("Format",selection:$s.outputFormat){Text("HTML").tag("html");Text("Word (.docx)").tag("docx")}.pickerStyle(.segmented)
    Picker("Edition",selection:$s.edition){Text("Web · linked sources").tag("web");Text("Kindle · reflow-friendly HTML").tag("kindle");Text("Reading · no references").tag("no-references");Text("Chicago · notes + bibliography").tag("chicago")}
    Toggle("Require a complete volume and current preface",isOn:$s.completeExport)
    Text("Partial drafts export saved articles. Kindle is a layout edition, not an EPUB or KPF package. Word exports use editable headings and a single-column contents list.").font(.caption).foregroundStyle(.secondary)
   }
   if s.edition=="chicago"{Panel(title:"Reference metadata"){Toggle("Research missing citation metadata using the selected API",isOn:$s.researchCitations);Stepper("Lookup limit: \(s.citationLimit)",value:$s.citationLimit,in:1...10000).disabled(!s.researchCitations);Text("Cached and manually supplied metadata are reused. Unresolved references appear in an adjacent citation-review report. Review all generated citations before publication.").foregroundStyle(.secondary)}}
   Button("Export volume…",systemImage:"square.and.arrow.up"){s.export()}.buttonStyle(Primary()).disabled(s.ready==0)
  }.disabled(s.busy)}
 }
 var activity:some View {VStack(alignment:.leading,spacing:14){HStack{Text("A record of the work.").font(.title.weight(.semibold));Spacer();Button("Clear display"){s.log=""}};Text("Completed entries, research briefs, errors, and usage records are saved in the project folder.").foregroundStyle(.secondary);NativeEditor(text:$s.log,size:12,editable:false).border(Color.secondary.opacity(0.2))}}
}
