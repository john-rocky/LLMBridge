import Foundation

public struct Glossary: Sendable, Codable, Equatable {
    public struct Entry: Sendable, Codable, Equatable {
        public let userTerm: String
        public let englishTerm: String
        public let preserveOriginal: Bool
        public let notes: String?

        public init(
            userTerm: String,
            englishTerm: String,
            preserveOriginal: Bool = false,
            notes: String? = nil
        ) {
            self.userTerm = userTerm
            self.englishTerm = englishTerm
            self.preserveOriginal = preserveOriginal
            self.notes = notes
        }
    }

    public let entries: [Entry]

    public init(entries: [Entry] = []) {
        self.entries = entries
    }

    public static func load(from url: URL) throws -> Glossary {
        let data = try Data(contentsOf: url)
        do {
            return try JSONDecoder().decode(Glossary.self, from: data)
        } catch {
            throw BridgeError.glossaryParseError(error.localizedDescription)
        }
    }

    public func merging(_ other: Glossary) -> Glossary {
        var seen = Set<String>()
        var merged: [Entry] = []
        for entry in entries + other.entries {
            let key = entry.userTerm.lowercased()
            if !seen.contains(key) {
                seen.insert(key)
                merged.append(entry)
            }
        }
        return Glossary(entries: merged)
    }

    public func applyToUserInput(_ text: String) -> String {
        var output = text
        for entry in entries where !entry.preserveOriginal {
            output = output.replacingOccurrences(
                of: entry.userTerm,
                with: entry.englishTerm
            )
        }
        return output
    }

    public func applyToEnglishOutput(_ text: String) -> String {
        var output = text
        for entry in entries {
            output = output.replacingOccurrences(
                of: entry.englishTerm,
                with: entry.userTerm,
                options: [.caseInsensitive]
            )
        }
        return output
    }

    public var protectedTerms: [String] {
        entries.filter { $0.preserveOriginal }.map { $0.userTerm }
    }
}
