# LLMBridge

A Swift package that **transparently routes prompts through English** to get the most out of small on-device LLMs (Apple Foundation Models, etc.) when your users speak a non-English language.

> **Why?** Small (~3B) on-device models are heavily English-biased in training. Output quality, instruction following, and structured-output reliability all degrade noticeably when prompted in Japanese / Korean / Chinese / etc. Routing user input through English fixes this — but doing it correctly (preserving code, terminology, output format) is fiddly. This library handles that for you.

```
[user input: ja]
    → [protect code/URLs/acronyms]
    → [translate ja → en]
    → [LLM (FoundationModels)]
    → [translate en → ja]
    → [restore protected terms]
    → [output: ja]
```

## Status

Early. Tested on macOS 26 with Swift 6.2. API may change.

## Requirements

- iOS 26.0+ / macOS 26.0+ (FoundationModels requirement)
- Swift 6.0+
- For `AppleTranslator`: iOS 18.0+ / macOS 15.0+

## Install

Swift Package Manager. Add to `Package.swift`:

```swift
.package(url: "https://github.com/YOUR_ORG/LLMBridge.git", from: "0.1.0"),
```

Then add `LLMBridge` to your target dependencies.

## Quickstart (SwiftUI + FoundationModels + Translation)

```swift
import SwiftUI
import Translation
import FoundationModels
import LLMBridge

struct ContentView: View {
    @State private var bridge = LLMBridge(
        llm: FoundationModelsAdapter(instructions: "Be concise."),
        userLanguage: .japanese
    )

    @State private var input = ""
    @State private var output = ""

    private let toEnConfig = AppleTranslator.makeForwardConfiguration(userLanguage: .japanese)
    private let fromEnConfig = AppleTranslator.makeReverseConfiguration(userLanguage: .japanese)
    @State private var toEn: TranslationSession?
    @State private var fromEn: TranslationSession?

    var body: some View {
        VStack {
            TextField("質問", text: $input)
            Button("送信") {
                Task { output = (try? await bridge.complete(input)) ?? "" }
            }
            Text(output)
        }
        .translationTask(toEnConfig) { session in
            toEn = session; refreshTranslator()
        }
        .translationTask(fromEnConfig) { session in
            fromEn = session; refreshTranslator()
        }
    }

    private func refreshTranslator() {
        guard let toEn, let fromEn else { return }
        bridge.setTranslator(AppleTranslator(
            userLanguage: .japanese,
            toEnglish: toEn,
            fromEnglish: fromEn
        ))
    }
}
```

## Core API

```swift
let bridge = LLMBridge(
    llm: someLLMAdapter,                  // FoundationModelsAdapter, or your own
    userLanguage: .japanese,              // user's native language
    translator: someTranslator,           // optional, set later via setTranslator()
    options: BridgeOptions()              // see below
)

// Simple text completion
let answer = try await bridge.complete("レビューのコツを3つ教えて")

// With per-call options
let json = try await bridge.complete(
    "感情分析: \(text)",
    options: BridgeOptions(
        translateOutput: false,                 // keep raw English/JSON
        outputFormat: .json,                    // injects "respond with JSON" instruction
        preserveTerms: ["MyBrand", "ProductX"]  // additional protection
    )
)

// Streaming (translates per-sentence, not per-token)
for try await chunk in bridge.stream("長めの解説をして") {
    print(chunk)
}
```

## Why is this not just "wrap a translate() call"?

Several details bite you in practice:

| Concern | What LLMBridge does |
|---|---|
| Code blocks get translated into broken syntax | `TermProtector` swaps them out for tokens before translation, restores after |
| Inline `` `code` `` mangled | Same |
| URLs / emails altered | Same |
| Acronyms (`API`, `JSON`, `HTTP`) get translated | Same — protected by lookaround regex that handles JP/EN boundaries |
| JSON output keys translated to non-English | `outputFormat: .json` skips output translation |
| Domain terminology drifts (投稿 ↔ post / article / submission) | `Glossary` lets you pin user-facing terms |
| Streaming + translation collide (translate needs full sentences) | Buffers per sentence boundary, flushes incrementally |
| User input is already English | Auto-detected, translation skipped |

## Glossary

Pin terminology so the translator/LLM stays consistent.

```swift
let glossary = Glossary(entries: [
    .init(userTerm: "投稿", englishTerm: "post"),
    .init(userTerm: "いいね", englishTerm: "like"),
    .init(userTerm: "MyBrand", englishTerm: "MyBrand", preserveOriginal: true),
])

let bridge = LLMBridge(
    llm: ...,
    userLanguage: .japanese,
    options: BridgeOptions(glossary: glossary)
)
```

Or load from JSON:

```json
{
  "entries": [
    { "userTerm": "投稿", "englishTerm": "post", "preserveOriginal": false, "notes": null },
    { "userTerm": "MyBrand", "englishTerm": "MyBrand", "preserveOriginal": true, "notes": "Brand name" }
  ]
}
```

```swift
let glossary = try Glossary.load(from: glossaryURL)
```

## Pluggable adapters

Both translator and LLM are protocols — swap in anything:

```swift
public protocol Translator: Sendable {
    func translate(_ text: String, from: Language, to: Language) async throws -> String
}

public protocol LLMAdapter: Sendable {
    func complete(_ prompt: String, instructions: String?) async throws -> String
    func stream(_ prompt: String, instructions: String?) -> AsyncThrowingStream<String, Error>
}
```

Built-in:

- `AppleTranslator` — wraps `Translation.TranslationSession`
- `FoundationModelsAdapter` — wraps `FoundationModels.LanguageModelSession`
- `IdentityTranslator`, `EchoLLMAdapter` — for tests
- `ClosureTranslator`, `ClosureLLMAdapter` — for quick prototyping

You can also plug in:

- A server-side translator (DeepL, Google Translate)
- Other on-device LLMs (`llama.cpp`, MLC LLM, ExecuTorch) via your own `LLMAdapter`
- A custom translator for languages Apple doesn't support yet

## Term protection rules

```swift
let rules = TermProtector.Rules(
    protectFencedCode: true,        // ```...```
    protectInlineCode: true,        // `...`
    protectURLs: true,              // http(s)://...
    protectEmails: true,
    protectAcronyms: true,          // ALL-CAPS 2+ chars
    minAcronymLength: 2,
    customPatterns: [#"v\d+\.\d+"#],   // e.g., "v1.2"
    literalTerms: ["商品ID", "MyBrand"]
)

let bridge = LLMBridge(
    llm: ...,
    userLanguage: .japanese,
    protector: TermProtector(rules: rules)
)
```

## Supported languages

`Language` is a thin wrapper over BCP-47 codes. Built-in constants:

`.english`, `.japanese`, `.korean`, `.chineseSimplified`, `.chineseTraditional`, `.spanish`, `.french`, `.german`, `.portuguese`, `.italian`, `.russian`, `.arabic`, `.hindi`, `.vietnamese`, `.thai`, `.indonesian`

Or `Language(code: "tr")` for anything else. Whether the pair actually works depends on your `Translator` (Apple Translation has its own list of supported pairs).

## What this library does NOT do

- **Translate-time caching.** Add your own layer if you need it.
- **Generic structured output (`@Generable`).** Use `FoundationModels` directly for that — translation of typed responses is brittle. This library focuses on text in / text out.
- **Other languages of LLMs.** If you target a non-English LLM, you don't need this library.

## Roadmap

- [ ] Benchmark suite: measure JP-direct vs EN-via-bridge quality on FM
- [ ] YAML glossary support
- [ ] Translation cache layer
- [ ] Adapters for Gemini Nano (Android), MLC LLM, llama.cpp
- [ ] Generable struct routing (translate `String` properties, leave other types alone)

## License

MIT.
