import Testing
@testable import LLMBridge

@Suite("TermProtector")
struct TermProtectorTests {
    @Test("Protects fenced code blocks")
    func fencedCode() {
        let protector = TermProtector()
        let input = "コードレビューして: ```swift\nlet x = 1\n``` の部分"
        let result = protector.protect(input)
        #expect(!result.text.contains("let x = 1"))
        #expect(result.mapping.count == 1)
        let restored = protector.restore(result.text, mapping: result.mapping)
        #expect(restored == input)
    }

    @Test("Protects inline code")
    func inlineCode() {
        let protector = TermProtector()
        let input = "`UIViewController` を継承して"
        let result = protector.protect(input)
        #expect(!result.text.contains("`UIViewController`"))
        let restored = protector.restore(result.text, mapping: result.mapping)
        #expect(restored == input)
    }

    @Test("Protects URLs")
    func urls() {
        let protector = TermProtector()
        let input = "詳しくは https://example.com/foo?bar=baz を参照"
        let result = protector.protect(input)
        #expect(!result.text.contains("https://example.com"))
        let restored = protector.restore(result.text, mapping: result.mapping)
        #expect(restored == input)
    }

    @Test("Protects acronyms")
    func acronyms() {
        let protector = TermProtector()
        let input = "JSONとAPIを使ってHTTPリクエスト"
        let result = protector.protect(input)
        #expect(!result.text.contains("JSON"))
        #expect(!result.text.contains("API"))
        #expect(!result.text.contains("HTTP"))
    }

    @Test("Protects custom literal terms")
    func customTerms() {
        let rules = TermProtector.Rules(literalTerms: ["商品ID", "ユーザー名"])
        let protector = TermProtector(rules: rules)
        let input = "商品IDとユーザー名を取得"
        let result = protector.protect(input)
        #expect(!result.text.contains("商品ID"))
        #expect(!result.text.contains("ユーザー名"))
        let restored = protector.restore(result.text, mapping: result.mapping)
        #expect(restored == input)
    }

    @Test("No protection when all rules disabled")
    func noProtection() {
        let rules = TermProtector.Rules(
            protectFencedCode: false,
            protectInlineCode: false,
            protectURLs: false,
            protectEmails: false,
            protectAcronyms: false
        )
        let protector = TermProtector(rules: rules)
        let result = protector.protect("plain text")
        #expect(result.text == "plain text")
        #expect(result.mapping.isEmpty)
    }

    @Test("Restores correctly with multiple protections")
    func multipleProtections() {
        let protector = TermProtector()
        let input = "APIを叩いて `result.json` をダウンロード、URLは https://api.example.com/v1"
        let result = protector.protect(input)
        let restored = protector.restore(result.text, mapping: result.mapping)
        #expect(restored == input)
    }
}
