import Foundation

public enum OutputFormat: Sendable, Equatable {
    case text
    case json
    case markdown
}

public struct BridgeOptions: Sendable {
    public var translateOutput: Bool
    public var outputFormat: OutputFormat
    public var preserveTerms: [String]
    public var glossary: Glossary?
    public var skipTranslationIfEnglish: Bool
    public var instructionsLanguage: Language

    public init(
        translateOutput: Bool = true,
        outputFormat: OutputFormat = .text,
        preserveTerms: [String] = [],
        glossary: Glossary? = nil,
        skipTranslationIfEnglish: Bool = true,
        instructionsLanguage: Language = .english
    ) {
        self.translateOutput = translateOutput
        self.outputFormat = outputFormat
        self.preserveTerms = preserveTerms
        self.glossary = glossary
        self.skipTranslationIfEnglish = skipTranslationIfEnglish
        self.instructionsLanguage = instructionsLanguage
    }

    public static let `default` = BridgeOptions()
}
