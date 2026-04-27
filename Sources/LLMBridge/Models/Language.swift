import Foundation

public struct Language: Hashable, Sendable, Codable {
    public let code: String

    public init(code: String) {
        self.code = code.lowercased()
    }

    public static let english = Language(code: "en")
    public static let japanese = Language(code: "ja")
    public static let korean = Language(code: "ko")
    public static let chineseSimplified = Language(code: "zh-hans")
    public static let chineseTraditional = Language(code: "zh-hant")
    public static let spanish = Language(code: "es")
    public static let french = Language(code: "fr")
    public static let german = Language(code: "de")
    public static let portuguese = Language(code: "pt")
    public static let italian = Language(code: "it")
    public static let russian = Language(code: "ru")
    public static let arabic = Language(code: "ar")
    public static let hindi = Language(code: "hi")
    public static let vietnamese = Language(code: "vi")
    public static let thai = Language(code: "th")
    public static let indonesian = Language(code: "id")
}

extension Language {
    public var localeIdentifier: String { code }

    public var isEnglish: Bool {
        code == "en" || code.hasPrefix("en-")
    }
}
