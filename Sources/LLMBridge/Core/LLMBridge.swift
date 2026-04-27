import Foundation

public final class LLMBridge: @unchecked Sendable {
    public let userLanguage: Language
    public var translator: Translator?
    public var llm: LLMAdapter
    public var options: BridgeOptions
    public var protector: TermProtector

    private let lock = NSLock()

    public init(
        llm: LLMAdapter,
        userLanguage: Language = .japanese,
        translator: Translator? = nil,
        options: BridgeOptions = .default,
        protector: TermProtector = TermProtector()
    ) {
        self.llm = llm
        self.userLanguage = userLanguage
        self.translator = translator
        self.options = options
        self.protector = protector
    }

    public func setTranslator(_ translator: Translator?) {
        lock.lock(); defer { lock.unlock() }
        self.translator = translator
    }

    public func complete(
        _ input: String,
        options: BridgeOptions? = nil
    ) async throws -> String {
        let opts = options ?? self.options
        let prepared = try await prepareEnglishPrompt(input, options: opts)
        let englishOutput: String
        do {
            englishOutput = try await llm.complete(
                prepared.englishPrompt,
                instructions: prepared.instructions
            )
        } catch let error as BridgeError {
            throw error
        } catch {
            throw BridgeError.llmFailed(underlying: error)
        }

        return try await postProcess(
            englishOutput: englishOutput,
            mapping: prepared.mapping,
            options: opts
        )
    }

    public func stream(
        _ input: String,
        options: BridgeOptions? = nil
    ) -> AsyncThrowingStream<String, Error> {
        let opts = options ?? self.options
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let prepared = try await prepareEnglishPrompt(input, options: opts)
                    var buffer = ""
                    let englishStream = llm.stream(
                        prepared.englishPrompt,
                        instructions: prepared.instructions
                    )

                    if !opts.translateOutput || self.userLanguage.isEnglish {
                        for try await chunk in englishStream {
                            let restored = self.protector.restore(chunk, mapping: prepared.mapping)
                            continuation.yield(restored)
                        }
                        continuation.finish()
                        return
                    }

                    for try await chunk in englishStream {
                        buffer += chunk
                        if let boundary = self.findFlushBoundary(in: buffer) {
                            let toFlush = String(buffer[..<boundary])
                            buffer = String(buffer[boundary...])
                            let translated = try await self.postProcess(
                                englishOutput: toFlush,
                                mapping: prepared.mapping,
                                options: opts
                            )
                            continuation.yield(translated)
                        }
                    }

                    if !buffer.isEmpty {
                        let translated = try await self.postProcess(
                            englishOutput: buffer,
                            mapping: prepared.mapping,
                            options: opts
                        )
                        continuation.yield(translated)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private struct PreparedPrompt {
        let englishPrompt: String
        let instructions: String?
        let mapping: [String: String]
    }

    private func prepareEnglishPrompt(
        _ input: String,
        options opts: BridgeOptions
    ) async throws -> PreparedPrompt {
        let glossaryApplied = opts.glossary?.applyToUserInput(input) ?? input

        var rules = protector.rules
        rules.literalTerms.append(contentsOf: opts.preserveTerms)
        if let glossary = opts.glossary {
            rules.literalTerms.append(contentsOf: glossary.protectedTerms)
        }
        let activeProtector = TermProtector(rules: rules)
        let protected = activeProtector.protect(glossaryApplied)

        let englishPrompt: String
        if userLanguage.isEnglish || (opts.skipTranslationIfEnglish && detectEnglish(protected.text)) {
            englishPrompt = protected.text
        } else {
            guard let translator = self.translator else {
                throw BridgeError.translatorNotConfigured
            }
            do {
                englishPrompt = try await translator.translate(
                    protected.text,
                    from: userLanguage,
                    to: .english
                )
            } catch let error as BridgeError {
                throw error
            } catch {
                throw BridgeError.translationFailed(underlying: error)
            }
        }

        let instructions = buildInstructions(opts: opts)
        return PreparedPrompt(
            englishPrompt: englishPrompt,
            instructions: instructions,
            mapping: protected.mapping
        )
    }

    private func postProcess(
        englishOutput: String,
        mapping: [String: String],
        options opts: BridgeOptions
    ) async throws -> String {
        var output = englishOutput

        if opts.outputFormat == .json && !opts.translateOutput {
            output = protector.restore(output, mapping: mapping)
            return output
        }

        if !opts.translateOutput || userLanguage.isEnglish {
            output = protector.restore(output, mapping: mapping)
            return output
        }

        let restoredEn = protector.restore(output, mapping: mapping)
        let glossaryApplied = opts.glossary?.applyToEnglishOutput(restoredEn) ?? restoredEn

        guard let translator = self.translator else {
            throw BridgeError.translatorNotConfigured
        }
        do {
            return try await translator.translate(
                glossaryApplied,
                from: .english,
                to: userLanguage
            )
        } catch let error as BridgeError {
            throw error
        } catch {
            throw BridgeError.translationFailed(underlying: error)
        }
    }

    private func buildInstructions(opts: BridgeOptions) -> String? {
        var parts: [String] = []
        switch opts.outputFormat {
        case .json:
            parts.append("Respond with valid JSON only. No prose, no code fences.")
        case .markdown:
            parts.append("Respond using GitHub-flavored Markdown.")
        case .text:
            break
        }
        parts.append("Respond in English.")
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    private func detectEnglish(_ text: String) -> Bool {
        let scalars = text.unicodeScalars
        guard !scalars.isEmpty else { return true }
        var asciiCount = 0
        var letterCount = 0
        for s in scalars {
            if s.value < 128 { asciiCount += 1 }
            if CharacterSet.letters.contains(s) { letterCount += 1 }
        }
        if letterCount == 0 { return true }
        return Double(asciiCount) / Double(scalars.count) > 0.92
    }

    private func findFlushBoundary(in buffer: String) -> String.Index? {
        let terminators: [Character] = [".", "!", "?", "\n", "。", "！", "？"]
        var lastIndex: String.Index?
        for index in buffer.indices {
            if terminators.contains(buffer[index]) {
                lastIndex = buffer.index(after: index)
            }
        }
        return lastIndex
    }
}
