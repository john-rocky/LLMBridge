import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
public final class FoundationModelsAdapter: LLMAdapter {
    private let session: LanguageModelSession

    public init(instructions: String? = nil) {
        if let instructions {
            self.session = LanguageModelSession(instructions: instructions)
        } else {
            self.session = LanguageModelSession()
        }
    }

    public init(session: LanguageModelSession) {
        self.session = session
    }

    public func complete(_ prompt: String, instructions: String?) async throws -> String {
        do {
            let response = try await session.respond(to: prompt)
            return response.content
        } catch {
            throw BridgeError.llmFailed(underlying: error)
        }
    }

    public func stream(_ prompt: String, instructions: String?) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let stream = session.streamResponse(to: prompt)
                    for try await partial in stream {
                        continuation.yield(String(describing: partial))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: BridgeError.llmFailed(underlying: error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

#endif
