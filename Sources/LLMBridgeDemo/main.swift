import SwiftUI
import Translation
import LLMBridge

#if canImport(FoundationModels)
import FoundationModels
#endif

private let testInputs: [String] = [
    "コードレビューのコツを3つ簡潔に教えて。",
    "iOSアプリで`UIViewController`を継承する際のベストプラクティスは？",
    "JSONとAPIを使ってHTTPリクエストを送る方法を300字以内で。"
]

@MainActor
final class Runner: ObservableObject {
    @Published var log: String = ""
    private var ran = false

    func run(toEn: TranslationSession?, fromEn: TranslationSession?) async {
        guard !ran, let toEn, let fromEn else { return }
        ran = true

        write("=== LLMBridge demo on macOS \(ProcessInfo.processInfo.operatingSystemVersionString) ===\n")

        await runTranslationOnly(toEn: toEn, fromEn: fromEn)

        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            checkFoundationModelsAvailability()
            await runFullBridge(toEn: toEn, fromEn: fromEn)
        }
        #else
        write("[skip] FoundationModels not available on this build.\n")
        #endif

        write("\n=== done ===\n")
        try? await Task.sleep(for: .milliseconds(300))
        exit(0)
    }

    private func runTranslationOnly(toEn: TranslationSession, fromEn: TranslationSession) async {
        write("\n--- Translation only ---\n")
        let translator = AppleTranslator(
            userLanguage: .japanese,
            toEnglish: toEn,
            fromEnglish: fromEn
        )
        for input in testInputs {
            do {
                let en = try await translator.translate(input, from: .japanese, to: .english)
                let ja = try await translator.translate(en, from: .english, to: .japanese)
                write("JA  > \(input)\n")
                write("EN  > \(en)\n")
                write("JA' > \(ja)\n\n")
            } catch {
                write("ERROR: \(error)\n")
            }
        }
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, *)
    private func checkFoundationModelsAvailability() {
        write("\n--- FoundationModels availability ---\n")
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            write("status: available\n")
        case .unavailable(let reason):
            write("status: unavailable (\(reason))\n")
            switch reason {
            case .deviceNotEligible:
                write("hint: this device cannot run Apple Intelligence.\n")
            case .appleIntelligenceNotEnabled:
                write("hint: Settings > Apple Intelligence & Siri で有効化してください。\n")
            case .modelNotReady:
                write("hint: モデルがまだダウンロード中。しばらく待ってから再実行。\n")
            @unknown default:
                write("hint: unknown reason.\n")
            }
        @unknown default:
            write("status: unknown\n")
        }
    }

    @available(macOS 26.0, *)
    private func runFullBridge(toEn: TranslationSession, fromEn: TranslationSession) async {
        write("\n--- Full bridge (Translation + FoundationModels) ---\n")
        let translator = AppleTranslator(
            userLanguage: .japanese,
            toEnglish: toEn,
            fromEnglish: fromEn
        )
        let llm = FoundationModelsAdapter(instructions: "Be concise. Reply in plain text.")
        let bridge = LLMBridge(
            llm: llm,
            userLanguage: .japanese,
            translator: translator
        )

        let prompt = "Swiftの`actor`と`class`の主な違いを箇条書きで3点。"
        write("PROMPT (ja) > \(prompt)\n")
        do {
            let answer = try await bridge.complete(prompt)
            write("ANSWER (ja) >\n\(answer)\n")
        } catch {
            write("ERROR: \(error)\n")
        }

        write("\n--- JSON mode (no output translation) ---\n")
        let jsonPrompt = "次の文の感情を JSON で返して: 「今日のミーティング最悪だった」"
        write("PROMPT (ja) > \(jsonPrompt)\n")
        do {
            let json = try await bridge.complete(
                jsonPrompt,
                options: BridgeOptions(translateOutput: false, outputFormat: .json)
            )
            write("ANSWER (en/json) > \(json)\n")
        } catch {
            write("ERROR: \(error)\n")
        }

        write("\n--- Code-protection check ---\n")
        let codePrompt = "次のコードを1文で説明: ```swift\nlet doubled = nums.map { $0 * 2 }\n```"
        write("PROMPT (ja) > \(codePrompt)\n")
        do {
            let answer = try await bridge.complete(codePrompt)
            write("ANSWER (ja) > \(answer)\n")
        } catch {
            write("ERROR: \(error)\n")
        }
    }
    #endif

    private func write(_ s: String) {
        FileHandle.standardOutput.write(Data(s.utf8))
        log += s
    }
}

struct DemoView: View {
    @StateObject private var runner = Runner()

    private let toEnConfig = AppleTranslator.makeForwardConfiguration(userLanguage: .japanese)
    private let fromEnConfig = AppleTranslator.makeReverseConfiguration(userLanguage: .japanese)
    @State private var toEn: TranslationSession?
    @State private var fromEn: TranslationSession?

    var body: some View {
        ScrollView {
            Text(runner.log.isEmpty ? "Preparing translation sessions..." : runner.log)
                .font(.system(.body, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .frame(minWidth: 720, minHeight: 480)
        .translationTask(toEnConfig) { session in
            toEn = session
            await maybeRun()
        }
        .translationTask(fromEnConfig) { session in
            fromEn = session
            await maybeRun()
        }
    }

    private func maybeRun() async {
        await runner.run(toEn: toEn, fromEn: fromEn)
    }
}

@main
struct LLMBridgeDemoApp: App {
    var body: some Scene {
        WindowGroup("LLMBridge demo") {
            DemoView()
        }
    }
}
