![Compendium — A research and encyclopedia builder](compendium-banner.png)

# Compendium

A native macOS workspace for planning, researching, editing, and publishing encyclopedias and subject guides. Compendium uses a bundled Python engine, with a SwiftUI interface and native text editors.

**[Download Compendium 0.1.1](https://github.com/FL2744/Compendium/releases/tag/v0.1.1)** — Apple silicon, macOS 15 or later. The app is Developer ID signed and Apple notarized. Download the ZIP, extract it, and move **Compendium.app** to Applications. Python does not need to be installed.

Technical paper (version 0.1 architecture): [PDF](paper/Compendium.pdf) · [Markdown](paper/Compendium.md) · [LaTeX](paper/Compendium.tex) · [Source bundle](paper/Compendium-Source.zip)

## A reference work you can revise

- Plan a volume from a subject, entry count, source domains, and editorial guidance.
- Add and refine entry titles, categories, and scopes.
- Research sources, generate articles in bounded batches, and resume saved work.
- Edit paragraphs and synopses in native text views; inspect their source links.
- Generate or revise a preface tied to the current articles.
- Export HTML or Word in web, Kindle-oriented, reading, and Chicago editions.
- Use your own OpenAI or Virginia Tech ARC key, with optional local dotfile storage.

![Compendium article editor with source links](paper/figures/native-articles.png)

*Figure 1. Native article editing and source inspection. Screenshots use prepared demonstration text, not results from a measured model evaluation.*

## Start a volume

1. Open **Project**, enter a subject, set the target count and approximate article length, and write editorial guidance. Create a project folder.
2. In **Connection**, choose OpenAI or Virginia Tech ARC and enter your key. Choose an available model.
3. Generate the article plan, refine its entries, and use **Build / Resume** or generate a selected article. Start with a small batch.
4. Review articles and their sources. Paragraphs retain trailing source identifiers such as `[1, 2]`; every paragraph must cite known sources, with at least two sources used overall.
5. Generate or edit the preface, then choose an export format and edition.

![Project scope and editorial guidance](paper/figures/native-project.png)

*Figure 2. Subject, scope, optional domain restrictions, and guidance remain editable throughout the project.*

## API connection and keys

OpenAI uses the Responses API with hosted web search. Its default model ID is **gpt-6-luna**. VT ARC uses Chat Completions and defaults to **gpt-oss-120b**. Model availability depends on your account; the app can fetch available IDs, and you can enter another supported model manually.

ARC research uses a separate public-web retrieval adapter: it searches Yahoo, DuckDuckGo, and Brave in sequence, downloads readable source pages, and supplies their text to ARC. If too few pages are readable, it uses Wikipedia search to discover cited source URLs and retrieves those underlying pages. Search snippets and model-invented URLs are not accepted as evidence. General discovery attempts at most 24 pages; the reference fallback extends the total limit to 48, retaining at most five readable sources. Activity reports search failures, blocked pages, domain exclusions, and readable-source counts. It requires at least two readable sources for article research. Website restrictions or unavailable search results can prevent generation; the app reports the failure and retains completed entries. OpenAI's hosted-search route is separate.

Keys can stay in memory or be saved explicitly to **`~/.compendium-credentials.json`**. This is a plaintext dotfile with owner-only permissions, containing separate keys for each provider. The app does not use Keychain. Keys are excluded from project files and are not passed as command-line arguments. **Load saved key**, **Save to dotfile**, and **Forget saved key** make storage explicit.

Generation sends your subject, guidance, drafts, and evidence to the selected provider. ARC research also sends queries to public search services and fetches source websites. Editing and ordinary exports work without API calls. OpenAI requests use `store=false`; provider data policies still apply.

![VT ARC connection controls](paper/figures/native-connection.png)

*Figure 3. Provider, model, credential storage, and data flow are visible in Connection.*

## Exports

| Edition | HTML | Word (.docx) | Purpose |
| --- | --- | --- | --- |
| Web | Yes | Yes | Linked paragraph sources and references |
| Kindle | Yes | Yes | Reading-oriented layout; not EPUB or KPF |
| Reading | Yes | Yes | Text without displayed references |
| Chicago | Yes | Yes | Notes and bibliography with metadata review |

Partial exports contain saved accepted entries. Complete exports require all planned entries and a current preface. Editing articles invalidates an earlier preface fingerprint until the preface is regenerated or saved after revision. Word exports use editable headings and a single-column contents list.

Chicago export reuses cached and manually supplied metadata. Optional API research can fill missing fields, subject to a lookup limit. Unresolved references appear in an adjacent `.citation-review.json` report. Review citations before publication.

![Chicago Word export controls](paper/figures/native-export.png)

*Figure 4. Format, edition, completeness, and optional citation research are independent choices.*

## Recovery and editorial limits

Projects contain `config.json`, `ideas.json`, `entries/`, `research/`, `reviews/`, `errors/`, `preface.json`, and `usage.jsonl`. JSON writes use atomic replacement; a project lock prevents concurrent cooperating writers. Existing project folders can be opened directly. Keep independent backups.

Each article receives at most two structural drafting attempts. Failures are saved and skipped so later entries can continue. Retry one entry or select **Retry skipped entries**. Stopping retains completed files; an in-flight request can still incur API usage.

**Ready means saved, not fact-checked.** The standard workflow validates citation structure but skips a separate AI fact-checking pass. Word limits are guidance. Read the sources, check factual support, assess coverage and bias, and edit before publishing. Batch and lookup limits bound work, not dollar cost.

The 0.1.1 release passed 58 Python tests, four Swift credential tests, and packaged exports for all eight edition/format combinations. Provider behavior was tested with controlled responses, not live paid inference. Live source retrieval was verified separately from model inference. A complete live ARC generation run remains unverified. All 60 bundled Mach-O binaries were audited for arm64 and macOS 15 deployment targets; the app was not tested on a physical macOS 15 machine.

## Terminal interface

The Python menu and CLI remain available. Use a virtual environment:

```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -e '.[word,arc]'
python -m compendium
```

For CLI generation, supply `OPENAI_API_KEY` through your shell environment. To use ARC, set `COMPENDIUM_PROVIDER='VT ARC'` and supply `ARC_API_KEY`; choose an ARC model in the project. The CLI reads environment credentials rather than the app's dotfile.

```sh
python -m compendium init projects/history --subject 'Libraries and cultural memory' --count 20
python -m compendium ideas projects/history
python -m compendium list projects/history
python -m compendium generate projects/history --limit 2
python -m compendium export projects/history --partial --format docx --edition chicago --offline-citations
```

Other commands include `add`, `model`, `build`, and `preface`. Run `python -m compendium --help` for command options. The interactive menu also supports guidance loaded from a text file.

## Build the native app

Use Xcode and a portable arm64 Python 3.13 distribution compatible with macOS 15. Create `native/.venv`, install `native/engine/requirements-lock.txt`, and run:

```sh
native/scripts/build.sh
```

The result is `native/dist/Compendium.app`. See [native build notes](native/README.md) for signing and notarization. The [AI encyclopedia](https://github.com/FL2744/Encyclopedia-of-Artificial-Intelligence) provides an earlier example publication; its original edition credits are historical records, not validation of this release.
