import Foundation

#if canImport(Translation)
@preconcurrency import Translation

@available(iOS 18.0, macOS 15.0, *)
@available(visionOS, unavailable)
@available(watchOS, unavailable)
@available(tvOS, unavailable)
public final class AppleTranslator: Translator, @unchecked Sendable {
    private let toEnglishSession: TranslationSession
    private let fromEnglishSession: TranslationSession?
    private let userLanguage: Language

    public init(
        userLanguage: Language,
        toEnglish: TranslationSession,
        fromEnglish: TranslationSession? = nil
    ) {
        self.userLanguage = userLanguage
        self.toEnglishSession = toEnglish
        self.fromEnglishSession = fromEnglish
    }

    public func translate(
        _ text: String,
        from source: Language,
        to target: Language
    ) async throws -> String {
        if source == target { return text }

        if target.isEnglish && source == userLanguage {
            do {
                let response = try await toEnglishSession.translate(text)
                return response.targetText
            } catch {
                throw BridgeError.translationFailed(underlying: error)
            }
        }

        if source.isEnglish && target == userLanguage {
            guard let session = fromEnglishSession else {
                throw BridgeError.translatorNotConfigured
            }
            do {
                let response = try await session.translate(text)
                return response.targetText
            } catch {
                throw BridgeError.translationFailed(underlying: error)
            }
        }

        throw BridgeError.unsupportedLanguagePair(from: source, to: target)
    }

    public func canTranslate(from source: Language, to target: Language) -> Bool {
        if source == target { return true }
        if target.isEnglish && source == userLanguage { return true }
        if source.isEnglish && target == userLanguage { return fromEnglishSession != nil }
        return false
    }
}

@available(iOS 18.0, macOS 15.0, *)
@available(visionOS, unavailable)
@available(watchOS, unavailable)
@available(tvOS, unavailable)
extension AppleTranslator {
    public static func makeForwardConfiguration(
        userLanguage: Language
    ) -> TranslationSession.Configuration {
        TranslationSession.Configuration(
            source: Locale.Language(identifier: userLanguage.localeIdentifier),
            target: Locale.Language(identifier: "en")
        )
    }

    public static func makeReverseConfiguration(
        userLanguage: Language
    ) -> TranslationSession.Configuration {
        TranslationSession.Configuration(
            source: Locale.Language(identifier: "en"),
            target: Locale.Language(identifier: userLanguage.localeIdentifier)
        )
    }
}

#endif
