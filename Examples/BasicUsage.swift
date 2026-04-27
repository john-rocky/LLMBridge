// Example: SwiftUI app using LLMBridge with Apple FoundationModels + Translation.
//
// This file is illustrative — it is not built as part of the package.
// Copy into your app target and adapt.

#if false

import SwiftUI
import Translation
import FoundationModels
import LLMBridge

@available(iOS 26.0, macOS 26.0, *)
struct ContentView: View {
    @State private var bridge: LLMBridge = {
        let llm = FoundationModelsAdapter(
            instructions: "You are a concise, helpful assistant."
        )
        return LLMBridge(llm: llm, userLanguage: .japanese)
    }()

    @State private var input: String = "コードレビューのコツを3つ教えて"
    @State private var output: String = ""
    @State private var isLoading = false

    private let toEnglishConfig = AppleTranslator.makeForwardConfiguration(
        userLanguage: .japanese
    )
    private let fromEnglishConfig = AppleTranslator.makeReverseConfiguration(
        userLanguage: .japanese
    )

    @State private var toEnglishSession: TranslationSession?
    @State private var fromEnglishSession: TranslationSession?

    var body: some View {
        VStack(spacing: 16) {
            TextField("質問", text: $input, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...6)

            Button(isLoading ? "実行中..." : "送信") {
                Task { await run() }
            }
            .disabled(isLoading || !isReady)

            ScrollView {
                Text(output).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .translationTask(toEnglishConfig) { session in
            toEnglishSession = session
            updateTranslator()
        }
        .translationTask(fromEnglishConfig) { session in
            fromEnglishSession = session
            updateTranslator()
        }
    }

    private var isReady: Bool {
        toEnglishSession != nil && fromEnglishSession != nil
    }

    private func updateTranslator() {
        guard let toEn = toEnglishSession, let fromEn = fromEnglishSession else { return }
        bridge.setTranslator(AppleTranslator(
            userLanguage: .japanese,
            toEnglish: toEn,
            fromEnglish: fromEn
        ))
    }

    private func run() async {
        isLoading = true
        defer { isLoading = false }
        do {
            output = try await bridge.complete(input)
        } catch {
            output = "Error: \(error.localizedDescription)"
        }
    }
}

#endif
