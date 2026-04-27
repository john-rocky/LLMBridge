import Testing
import Foundation
@testable import LLMBridge

@Suite("Glossary")
struct GlossaryTests {
    @Test("Applies user-to-english substitutions")
    func userToEnglish() {
        let glossary = Glossary(entries: [
            .init(userTerm: "投稿", englishTerm: "post"),
            .init(userTerm: "いいね", englishTerm: "like"),
        ])
        let result = glossary.applyToUserInput("最新の投稿にいいねする")
        #expect(result == "最新のpostにlikeする")
    }

    @Test("Skips entries marked preserveOriginal")
    func preserveOriginal() {
        let glossary = Glossary(entries: [
            .init(userTerm: "MyBrand", englishTerm: "MyBrand", preserveOriginal: true),
            .init(userTerm: "投稿", englishTerm: "post"),
        ])
        let result = glossary.applyToUserInput("MyBrandの投稿")
        #expect(result == "MyBrandのpost")
        #expect(glossary.protectedTerms.contains("MyBrand"))
    }

    @Test("Applies english-to-user substitutions on output")
    func englishToUser() {
        let glossary = Glossary(entries: [
            .init(userTerm: "投稿", englishTerm: "post"),
        ])
        let result = glossary.applyToEnglishOutput("Your latest post is here")
        #expect(result == "Your latest 投稿 is here")
    }

    @Test("Merges glossaries without duplicates")
    func merging() {
        let a = Glossary(entries: [.init(userTerm: "A", englishTerm: "a")])
        let b = Glossary(entries: [
            .init(userTerm: "A", englishTerm: "different"),
            .init(userTerm: "B", englishTerm: "b"),
        ])
        let merged = a.merging(b)
        #expect(merged.entries.count == 2)
        #expect(merged.entries.first?.englishTerm == "a")
    }

    @Test("Loads glossary from JSON")
    func loadJSON() throws {
        let json = """
        {
          "entries": [
            { "userTerm": "投稿", "englishTerm": "post", "preserveOriginal": false, "notes": null }
          ]
        }
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("glossary-\(UUID()).json")
        try json.data(using: .utf8)!.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let glossary = try Glossary.load(from: url)
        #expect(glossary.entries.count == 1)
        #expect(glossary.entries.first?.userTerm == "投稿")
    }
}
