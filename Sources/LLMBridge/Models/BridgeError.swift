import Foundation

public enum BridgeError: Error, Sendable {
    case translatorNotConfigured
    case unsupportedLanguagePair(from: Language, to: Language)
    case translationFailed(underlying: Error)
    case llmFailed(underlying: Error)
    case outputFormatViolation(expected: OutputFormat, received: String)
    case glossaryParseError(String)
}

extension BridgeError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .translatorNotConfigured:
            return "Translator is not configured. Set bridge.translator before calling complete/stream."
        case .unsupportedLanguagePair(let from, let to):
            return "Unsupported language pair: \(from.code) -> \(to.code)"
        case .translationFailed(let error):
            return "Translation failed: \(error.localizedDescription)"
        case .llmFailed(let error):
            return "LLM call failed: \(error.localizedDescription)"
        case .outputFormatViolation(let expected, _):
            return "Output did not match expected format: \(expected)"
        case .glossaryParseError(let detail):
            return "Glossary parse error: \(detail)"
        }
    }
}
