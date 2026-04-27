import Foundation

public protocol Translator: Sendable {
    func translate(
        _ text: String,
        from source: Language,
        to target: Language
    ) async throws -> String

    func canTranslate(from source: Language, to target: Language) -> Bool
}

extension Translator {
    public func canTranslate(from source: Language, to target: Language) -> Bool {
        true
    }
}

public struct IdentityTranslator: Translator {
    public init() {}

    public func translate(
        _ text: String,
        from source: Language,
        to target: Language
    ) async throws -> String {
        text
    }
}

public struct ClosureTranslator: Translator {
    private let handler: @Sendable (String, Language, Language) async throws -> String

    public init(_ handler: @escaping @Sendable (String, Language, Language) async throws -> String) {
        self.handler = handler
    }

    public func translate(
        _ text: String,
        from source: Language,
        to target: Language
    ) async throws -> String {
        try await handler(text, source, target)
    }
}
