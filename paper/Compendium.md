# Compendium: A Native macOS Workspace for Research and Encyclopedia Production

William Taggart  
Modern and Classical Languages and Literatures, Virginia Tech  
wtaggart@vt.edu

Technical report. December 13, 2026. Version 0.1.

## Abstract

Compendium combines a native macOS workspace with a Python pipeline for planning, researching, composing, reviewing, and exporting encyclopedia entries. The application retains article-level recovery, source-linked paragraphs, editable summaries, preface generation, and several publication editions. Users supply OpenAI or Virginia Tech Advanced Research Computing credentials, optionally stored in an owner-readable local dotfile. This report explains the process boundary, provider-specific research routes, structural validation, persistence, and export behavior of version 0.1. Automated and interface checks establish bounded operational behavior; they do not establish factual accuracy, coverage, or the quality of generated reference works.

## Purpose and Research Context

Creating a reference work requires more than producing a sequence of plausible articles. An editor must decide what belongs in the volume, control overlaps, gather evidence, preserve source relationships, and revise the collection as a whole. Compendium organizes those tasks into a local project that can survive interrupted generation and remain editable after automated drafting. Its intended users include educators and researchers preparing subject guides, explanatory collections, and preliminary reference material for subsequent editorial review.

Research on long-form generation helps explain why planning and evidence collection are separate stages. STORM studies the prewriting problem through perspective discovery, research conversations, and outline construction [1]. Retrieval-augmented generation combines language generation with external information rather than relying exclusively on stored model knowledge [2]. Compendium adopts this broader separation of evidence acquisition and composition, but does not implement STORM's conversation strategy or RAG's trained dense retrieval architecture. Its article plan, evidence brief, and saved draft are inspectable intermediate products.

WebGPT connects browsing with reference collection to support human assessment [3], while GopherCite studies answers accompanied by supporting quotations and the option to abstain [4]. These approaches motivate retaining evidence alongside prose. Compendium stores source URLs and paragraph-level source identifiers, not verified quotations or a learned abstention policy. The distinction matters: ALCE evaluates fluency, correctness, and citation quality separately [5], and work on generative search distinguishes comprehensive support from accurate citation attribution [6]. A syntactically valid citation can still point to a source that fails to support its paragraph.

Evaluation must also look below the article level. FActScore decomposes generated prose into atomic factual claims [7], making clear why a single accepted/rejected label is insufficient for judging a long reference entry. FreshLLMs examines search augmentation for changing world knowledge [8]; a source retrieved today can nevertheless be outdated, irrelevant, or misunderstood. Long-context experiments show that the position of evidence can affect its use [9]. Self-RAG further treats retrieval and critique as decisions that can be learned jointly [10]. Compendium provides a practical editing and recovery environment around a simpler pipeline. These studies identify evaluation requirements and possible improvements, not evidence that this application achieves their reported results.

## Native Architecture and Project Workflow

The release is an Apple-silicon macOS application targeting macOS 15 and later. SwiftUI provides windows and controls, while AppKit text views supply native editing, Unicode text, undo, and find. A bundled Python executable performs project operations. The interface contains Project, Connection, Articles, Preface, Export, and Activity views; the terminal menu and command-line commands remain available from the source package. No browser interface is embedded in the app.

A user starts by choosing a subject, target entry count, approximate article length, optional source-domain restrictions, and editorial guidance. Guidance can specify readership, terminology, coverage priorities, tone, and perspectives to include. Figure 1 shows these controls in a prepared demonstration volume. The target count defines planning and completion conditions; minimum and maximum word counts are instructions to the standard drafting workflow rather than strict acceptance thresholds. Saving revised settings retains existing entries, so the editor must decide whether earlier articles remain consistent with a changed scope.

![Native project controls with subject, article count, source domains, and editorial guidance.](figures/native-project.png)

**Figure 1.** Project scope and guidance for a prepared Libraries & Cultural Memory demonstration. Its two saved entries and six-item plan illustrate interface state, not measured model performance.

Each interface operation starts a child process. A JSON request travels over standard input, and newline-delimited JSON events return results, progress, or errors over standard output. Credentials travel in the input pipe rather than command-line arguments. Background process handling keeps network and export operations off the interface thread. The bridge calls the existing Python planning, drafting, storage, bibliography, and export modules; it also translates saved paragraphs into editable text and back. Completed work is read from the project folder after an operation.

Projects are ordinary directories. Configuration and the plan are stored in config.json and ideas.json; accepted articles, evidence briefs, structural reports, and failures occupy entries/, research/, reviews/, and errors/. The preface has its own file, and usage.jsonl records provider response information. JSON writes use a temporary file, flush and synchronization, followed by replacement. A nonblocking project lock prevents cooperating processes from writing concurrently. These mechanisms support recovery but are not a substitute for independent backups or version history.

## Providers, Credentials, and Research

Connection settings select OpenAI or VT ARC, accept a personal key, and allow a model identifier to be entered or fetched from the provider's model list. The initial OpenAI identifier is gpt-6-luna; switching to ARC selects gpt-oss-120b. These are defaults, not guarantees of account access or compatibility with every endpoint feature. Figure 2 shows ARC configuration without a credential entered.

![Connection settings with Virginia Tech ARC selected, an empty key field, model ID, and data-flow explanation.](figures/native-connection.png)

**Figure 2.** Provider selection, optional dotfile storage, model discovery, and the distinct ARC research route are visible before generation.

Keys may remain in memory or be explicitly saved in ~/.compendium-credentials.json. The file stores separate provider values as plaintext, with owner-only permissions. The credential store rejects symbolic links, multiple hard links, unexpected ownership, and malformed content, and uses atomic replacement for updates. The application does not use Keychain and does not place credentials in project configuration. File permissions limit ordinary access by other accounts; they do not encrypt the key or protect it from software running as the same user. Generation sends the subject, guidance, drafts, and retrieved evidence to the selected provider.

The OpenAI route uses the Responses API, structured JSON output where required, and hosted web search for research. Optional domain restrictions become search filters. Responses request store=false, which does not replace the provider's applicable data policies. The client retries selected rate-limit and server errors at most four times. Drafting calls use a 14,000-token output ceiling; provider limits and model behavior may impose additional constraints.

The ARC route uses Chat Completions with an 8,000-token output ceiling. Schema requirements are included in the request and validated locally. Truncated responses are rejected. Because this route does not rely on hosted OpenAI web search, a separate retrieval adapter asks the model for search queries, queries public search services, and fetches readable HTML or text pages. It considers at most 24 candidate URLs and retains at most five readable sources, with a two-megabyte response cap and a 14,000-character text cap per page. Source-domain restrictions also apply to fetched hosts. Requests reject nonpublic resolved addresses and recheck redirects; these checks are a bounded network precaution rather than a comprehensive browser security model.

Ordinary article research requires at least two readable sources; reference-metadata lookup can use one. If retrieval cannot meet the threshold, the operation reports the shortage instead of composing from snippets alone. Search-service availability, website restrictions, network conditions, and evidence truncation remain practical limitations. Queries leave the computer for public search services, and source websites receive retrieval requests. The fetched documents are supplied to ARC as evidence, with instructions to treat their content as data. Prompt instructions do not eliminate prompt-injection or source-quality risks.

## Composition, Editing, and Recovery

Planning assigns stable entry identifiers, categories, titles, and scopes. Duplicate titles are rejected; users can add or refine pending entries. Build / Resume plans missing entries and processes a bounded batch. Already accepted articles are retained. Failed entries receive saved error records and can be retried explicitly or included by selecting Retry skipped entries. Stopping interrupts the current process; articles already written remain available, although an in-flight request may have incurred usage without producing a saved article.

For each entry, the engine first obtains an evidence brief and source list, then requests paragraph text and a short synopsis. Standard drafting permits two attempts to repair structural problems. Every paragraph must contain text and refer only to known source identifiers, the article must cite at least two distinct sources overall, and the synopsis must be nonempty. Length is advisory in this mode. The current workflow explicitly skips a separate AI fact-checking pass. A Ready status means that an article is saved for editing, not that its facts have been independently verified.

Figure 3 shows the article editor and source links. Saved paragraphs appear as editable text with trailing identifiers such as `1, 2` in brackets. Saving parses these identifiers and checks their relationship to the existing source list. Users can revise wording and the synopsis while preserving the evidence mapping. The source links open for inspection; the application does not automatically test whether each cited page entails each claim. An editor can therefore save structurally valid prose whose factual support still needs attention.

![Article list, editable paragraph text, synopsis, and expanded source links.](figures/native-articles.png)

**Figure 3.** Native article editing preserves paragraph source identifiers and exposes the associated links. The displayed prose explicitly identifies itself as prepared demonstration text.

Errors and research briefs remain in the project folder for inspection. The Activity view displays progress, while usage records preserve available response identifiers and token information. A batch limit bounds the number of attempted articles, not monetary cost: research, drafting retries, and optional reference lookups can each add requests. There is no built-in dollar budget. Unexpected engine termination produces an error; stopping deliberately reloads the saved project state. These distinctions prevent a failed subprocess from becoming an automatic restart loop.

## Preface and Publication Editions

The preface summarizes the saved article synopses rather than simply expanding the topic list. Its prompt asks for scope, thematic connections, limits, a transparent production account, and an invitation to contribute corrections. Generated prefaces require a complete article set. A fingerprint connects the saved preface to the accepted entries; article changes make an earlier preface stale for full export. Figure 4 shows the editable preface view. Saving a manual revision records the current fingerprint, so the editor remains responsible for ensuring that the text actually reflects the updated volume.

![Editable preface with generation and save controls above prepared demonstration paragraphs.](figures/native-preface.png)

**Figure 4.** Preface editing and refresh controls. Generation is disabled for this incomplete demonstration volume; its prepared introduction can still be reviewed and edited.

Compendium exports HTML and editable Word documents in four editions: linked-source web, Kindle-oriented layout, reading without references, and Chicago notes with bibliography. Figure 5 shows Chicago Word export. The Kindle edition is a layout option, not an EPUB or KPF package. Word output uses document headings and a single-column contents list; it is not a page-identical reproduction of the HTML presentation. Partial export uses saved accepted entries, while complete export additionally requires the full plan and a current preface.

![Word and Chicago edition selected with optional citation-metadata research disabled.](figures/native-export.png)

**Figure 5.** Export controls separate format, edition, completeness, and optional reference research. An offline Chicago export was exercised through these native controls.

Chicago output reuses cached or manually supplied reference metadata and can optionally research missing fields through the selected provider. A lookup limit bounds new metadata requests. Unresolved references are reported in an adjacent citation-review JSON file. Ordinary exports and editing require no model call; metadata research is a separate opt-in operation. Removing references in the reading edition changes presentation rather than establishing that source support is unnecessary. Citation formatting and metadata should be reviewed before publication.

## Verification and Limits

The release checks include 53 passing Python tests and four Swift credential-storage tests. Python coverage combines retained workflow tests with checks of provider request construction, ARC truncation rejection, structured-output validation, public-URL restrictions, mocked page retrieval, bridge edits, citation preservation, preface invalidation, and model discovery. Credential tests exercise separate providers and unsafe-file handling. Network/provider tests use controlled responses; no live paid inference was used for this release verification.

The packaged engine exported all eight combinations of four editions and two formats from prepared local data. An additional native interface exercise opened the demonstration project, inspected article sources, changed provider settings, and exported a Chicago Word document without a key. Five live captures document the interface. These activities verify specific paths, not accessibility completeness, large-project performance, or factual effectiveness. Public-page research smoke checks encountered unavailable results and HTTP 403 responses, so an end-to-end live ARC research run was not established in this environment.

The distribution bundles its Python runtime and dependencies. An audit of 60 Mach-O binaries confirmed arm64 support and minimum deployment versions no later than macOS 15. The app is signed with a Developer ID and submitted to Apple's notarization service, with the accepted ticket stapled to the distributed bundle. Deployment-target inspection is not equivalent to testing on a physical macOS 15 system. The released binary targets Apple silicon; an Intel build is not included.

Future evaluation should measure coverage and redundancy across a complete plan, factual precision at the claim level, citation support and completeness, editorial effort, and recovery under realistic failures. Provider comparisons should use matched topics and explicit budgets. Search and model changes can alter results even when local project settings are unchanged. Compendium makes the intermediate work available for review, but it cannot establish authority, independence, or truth merely by attaching sources to generated text.

## AI Disclosure

Codex assisted with development of the native application, provider integration, testing, and preparation of this report, including drafting, revision, and document production. The owl artwork and repository banner were produced with an image-generation tool. Application screenshots are live captures containing prepared demonstration text. The report distinguishes implementation evidence from proposed capabilities and states the limits of verification. Responsibility for the final text and its claims remains with the author.

## References

1. Yijia Shao, Yucheng Jiang, Theodore Kanell, Peter Xu, Omar Khattab, Monica Lam. 2024. [Assisting in Writing Wikipedia-like Articles From Scratch with Large Language Models](https://aclanthology.org/2024.naacl-long.347/). Proceedings of NAACL-HLT, Volume 1, 6252–6278.

2. Patrick Lewis, Ethan Perez, Aleksandra Piktus, Fabio Petroni, Vladimir Karpukhin, Naman Goyal, Heinrich Küttler, Mike Lewis, Wen-tau Yih, Tim Rocktäschel, Sebastian Riedel, Douwe Kiela. 2020. [Retrieval-Augmented Generation for Knowledge-Intensive NLP Tasks](https://papers.nips.cc/paper/2020/hash/6b493230205f780e1bc26945df7481e5-Abstract.html). Advances in Neural Information Processing Systems 33, 9459–9474.

3. Reiichiro Nakano, Jacob Hilton, Suchir Balaji, Jeff Wu, Long Ouyang, Christina Kim, Christopher Hesse, Shantanu Jain, Vineet Kosaraju, William Saunders, Xu Jiang, Karl Cobbe, Tyna Eloundou, Gretchen Krueger, Kevin Button, Matthew Knight, Benjamin Chess, John Schulman. 2021. [WebGPT: Browser-assisted question-answering with human feedback](https://arxiv.org/abs/2112.09332). arXiv:2112.09332.

4. Jacob Menick, Maja Trebacz, Vladimir Mikulik, John Aslanides, Francis Song, Martin Chadwick, Mia Glaese, Susannah Young, Lucy Campbell-Gillingham, Geoffrey Irving, Nat McAleese. 2022. [Teaching language models to support answers with verified quotes](https://arxiv.org/abs/2203.11147). arXiv:2203.11147.

5. Tianyu Gao, Howard Yen, Jiatong Yu, Danqi Chen. 2023. [Enabling Large Language Models to Generate Text with Citations](https://aclanthology.org/2023.emnlp-main.398/). Proceedings of EMNLP, 6465–6488.

6. Nelson Liu, Tianyi Zhang, Percy Liang. 2023. [Evaluating Verifiability in Generative Search Engines](https://aclanthology.org/2023.findings-emnlp.467/). Findings of EMNLP, 7001–7025.

7. Sewon Min, Kalpesh Krishna, Xinxi Lyu, Mike Lewis, Wen-tau Yih, Pang Koh, Mohit Iyyer, Luke Zettlemoyer, Hannaneh Hajishirzi. 2023. [FActScore: Fine-grained Atomic Evaluation of Factual Precision in Long Form Text Generation](https://aclanthology.org/2023.emnlp-main.741/). Proceedings of EMNLP, 12076–12100.

8. Tu Vu, Mohit Iyyer, Xuezhi Wang, Noah Constant, Jerry Wei, Jason Wei, Chris Tar, Yun-Hsuan Sung, Denny Zhou, Quoc Le, Thang Luong. 2024. [FreshLLMs: Refreshing Large Language Models with Search Engine Augmentation](https://aclanthology.org/2024.findings-acl.813/). Findings of ACL, 13697–13720.

9. Nelson F. Liu, Kevin Lin, John Hewitt, Ashwin Paranjape, Michele Bevilacqua, Fabio Petroni, Percy Liang. 2024. [Lost in the Middle: How Language Models Use Long Contexts](https://aclanthology.org/2024.tacl-1.9/). Transactions of the Association for Computational Linguistics 12, 157–173.

10. Akari Asai, Zeqiu Wu, Yizhong Wang, Avirup Sil, Hannaneh Hajishirzi. 2023. [Self-RAG: Learning to Retrieve, Generate, and Critique through Self-Reflection](https://arxiv.org/abs/2310.11511). arXiv:2310.11511.

## Suggested Citation

William Taggart. 2026. Compendium: A Native macOS Workspace for Research and Encyclopedia Production. Technical report. Modern and Classical Languages and Literatures, Virginia Tech. https://github.com/FL2744/Compendium
