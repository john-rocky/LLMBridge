import Foundation

public protocol LLMAdapter: Sendable {
    func complete(_ prompt: String, instructions: String?) async throws -> String
    func stream(_ prompt: String, instructions: String?) -> AsyncThrowingStream<String, Error>
}

extension LLMAdapter {
    public func complete(_ prompt: String) async throws -> String {
        try await complete(prompt, instructions: nil)
    }

    public func stream(_ prompt: String) -> AsyncThrowingStream<String, Error> {
        stream(prompt, instructions: nil)
    }
}

public struct EchoLLMAdapter: LLMAdapter {
    private let prefix: String

    public init(prefix: String = "ECHO: ") {
        self.prefix = prefix
    }

    public func complete(_ prompt: String, instructions: String?) async throws -> String {
        prefix + prompt
    }

    public func stream(_ prompt: String, instructions: String?) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield(prefix + prompt)
            continuation.finish()
        }
    }
}

public struct ClosureLLMAdapter: LLMAdapter {
    private let completeHandler: @Sendable (String, String?) async throws -> String

    public init(_ handler: @escaping @Sendable (String, String?) async throws -> String) {
        self.completeHandler = handler
    }

    public func complete(_ prompt: String, instructions: String?) async throws -> String {
        try await completeHandler(prompt, instructions)
    }

    public func stream(_ prompt: String, instructions: String?) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let result = try await completeHandler(prompt, instructions)
                    continuation.yield(result)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}
