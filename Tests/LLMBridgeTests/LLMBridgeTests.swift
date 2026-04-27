import Testing
import Foundation
@testable import LLMBridge

private final class Holder<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: T
    init(_ initial: T) { self._value = initial }
    var value: T {
        get { lock.lock(); defer { lock.unlock() }; return _value }
        set { lock.lock(); defer { lock.unlock() }; _value = newValue }
    }
}

@Suite("LLMBridge")
struct LLMBridgeTests {
    @Test("English passthrough does not call translator")
    func englishPassthrough() async throws {
        let llm = EchoLLMAdapter()
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .english,
            translator: nil
        )
        let result = try await bridge.complete("Hello world")
        #expect(result.contains("Hello world"))
    }

    @Test("Translator is required for non-english user language")
    func translatorRequired() async {
        let llm = EchoLLMAdapter()
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .japanese,
            translator: nil,
            options: BridgeOptions(skipTranslationIfEnglish: false)
        )
        await #expect(throws: BridgeError.self) {
            try await bridge.complete("こんにちは")
        }
    }

    @Test("Round-trip with mock translators")
    func roundTrip() async throws {
        let translator = ClosureTranslator { text, from, to in
            if from == .japanese && to == .english {
                return "[en] " + text
            }
            if from == .english && to == .japanese {
                return "[ja] " + text
            }
            return text
        }
        let llm = ClosureLLMAdapter { prompt, _ in
            "RESPONSE TO: \(prompt)"
        }
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .japanese,
            translator: translator
        )
        let result = try await bridge.complete("こんにちは")
        #expect(result.hasPrefix("[ja] "))
        #expect(result.contains("RESPONSE TO"))
    }

    @Test("Term protection round-trips through pipeline")
    func termProtectionPreserved() async throws {
        let translator = ClosureTranslator { text, _, _ in
            text.uppercased()
        }
        let llm = ClosureLLMAdapter { prompt, _ in prompt }
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .japanese,
            translator: translator,
            options: BridgeOptions(translateOutput: false)
        )
        let result = try await bridge.complete("コード `let x = 1` をレビュー")
        #expect(result.contains("`let x = 1`"))
    }

    @Test("translateOutput=false returns english")
    func noOutputTranslation() async throws {
        let translator = ClosureTranslator { text, from, to in
            if to == .english { return "EN:" + text }
            return "JA:" + text
        }
        let llm = ClosureLLMAdapter { prompt, _ in "answer" }
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .japanese,
            translator: translator,
            options: BridgeOptions(translateOutput: false)
        )
        let result = try await bridge.complete("質問")
        #expect(result == "answer")
    }

    @Test("JSON mode adds instructions and skips output translation")
    func jsonMode() async throws {
        let translator = ClosureTranslator { text, _, _ in text }
        let captured = Holder<String?>(nil)
        let llm = ClosureLLMAdapter { _, instructions in
            captured.value = instructions
            return "{\"ok\": true}"
        }
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .japanese,
            translator: translator,
            options: BridgeOptions(translateOutput: false, outputFormat: .json)
        )
        let result = try await bridge.complete("JSONで返して")
        #expect(result == "{\"ok\": true}")
        #expect(captured.value?.contains("JSON") == true)
    }

    @Test("Glossary substitution applies before translation")
    func glossarySubstitution() async throws {
        let captured = Holder<String?>(nil)
        let translator = ClosureTranslator { text, _, _ in text }
        let llm = ClosureLLMAdapter { prompt, _ in
            captured.value = prompt
            return "ok"
        }
        let glossary = Glossary(entries: [
            .init(userTerm: "投稿", englishTerm: "post")
        ])
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .japanese,
            translator: translator,
            options: BridgeOptions(translateOutput: false, glossary: glossary)
        )
        _ = try await bridge.complete("最新の投稿を取得")
        #expect(captured.value?.contains("post") == true)
        #expect(captured.value?.contains("投稿") == false)
    }

    @Test("Streaming yields output")
    func streaming() async throws {
        let llm = EchoLLMAdapter(prefix: "")
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .english,
            translator: nil
        )
        var collected = ""
        for try await chunk in bridge.stream("Hello") {
            collected += chunk
        }
        #expect(collected == "Hello")
    }
}
