import Foundation

public struct ProtectedText: Sendable {
    public let text: String
    public let mapping: [String: String]

    public init(text: String, mapping: [String: String]) {
        self.text = text
        self.mapping = mapping
    }
}

public struct TermProtector: Sendable {
    public struct Rules: Sendable {
        public var protectFencedCode: Bool
        public var protectInlineCode: Bool
        public var protectURLs: Bool
        public var protectEmails: Bool
        public var protectAcronyms: Bool
        public var minAcronymLength: Int
        public var customPatterns: [String]
        public var literalTerms: [String]

        public init(
            protectFencedCode: Bool = true,
            protectInlineCode: Bool = true,
            protectURLs: Bool = true,
            protectEmails: Bool = true,
            protectAcronyms: Bool = true,
            minAcronymLength: Int = 2,
            customPatterns: [String] = [],
            literalTerms: [String] = []
        ) {
            self.protectFencedCode = protectFencedCode
            self.protectInlineCode = protectInlineCode
            self.protectURLs = protectURLs
            self.protectEmails = protectEmails
            self.protectAcronyms = protectAcronyms
            self.minAcronymLength = minAcronymLength
            self.customPatterns = customPatterns
            self.literalTerms = literalTerms
        }

        public static let `default` = Rules()
    }

    public let rules: Rules

    public init(rules: Rules = .default) {
        self.rules = rules
    }

    private static let tokenPrefix = "Kx"
    private static let tokenSuffix = "xK"

    public func protect(_ input: String) -> ProtectedText {
        var output = input
        var mapping: [String: String] = [:]
        var counter = 0

        func token() -> String {
            defer { counter += 1 }
            return "\(Self.tokenPrefix)\(counter)\(Self.tokenSuffix)"
        }

        func substitute(pattern: String, options: NSRegularExpression.Options = []) {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return }
            let range = NSRange(output.startIndex..., in: output)
            let matches = regex.matches(in: output, range: range)
            for match in matches.reversed() {
                guard let r = Range(match.range, in: output) else { continue }
                let original = String(output[r])
                let placeholder = token()
                mapping[placeholder] = original
                output.replaceSubrange(r, with: placeholder)
            }
        }

        for term in rules.literalTerms {
            let escaped = NSRegularExpression.escapedPattern(for: term)
            substitute(pattern: escaped)
        }

        for pattern in rules.customPatterns {
            substitute(pattern: pattern)
        }

        if rules.protectFencedCode {
            substitute(pattern: "```[\\s\\S]*?```")
        }
        if rules.protectInlineCode {
            substitute(pattern: "`[^`\\n]+`")
        }
        if rules.protectURLs {
            substitute(pattern: "https?://[^\\s]+")
        }
        if rules.protectEmails {
            substitute(pattern: "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}")
        }
        if rules.protectAcronyms {
            let n = max(2, rules.minAcronymLength)
            substitute(pattern: "(?<![A-Z0-9])[A-Z][A-Z0-9]{\(n - 1),}(?![A-Z0-9])")
        }

        return ProtectedText(text: output, mapping: mapping)
    }

    public func restore(_ text: String, mapping: [String: String]) -> String {
        var output = text
        let tokens = mapping.keys.sorted { $0.count > $1.count }
        for tokenKey in tokens {
            guard let original = mapping[tokenKey] else { continue }
            output = output.replacingOccurrences(
                of: tokenKey,
                with: original,
                options: [.caseInsensitive]
            )
        }
        return output
    }
}
