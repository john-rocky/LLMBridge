import SwiftUI
import Translation
import FoundationModels
import LLMBridge

struct ContentView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case complete = "回答"
        case stream = "ストリーム"
        case json = "JSON抽出"
        var id: String { rawValue }
    }

    @State private var bridge: LLMBridge
    @State private var input: String = "Swiftの`actor`と`class`の主な違いを箇条書きで3点。"
    @State private var output: String = ""
    @State private var mode: Mode = .complete
    @State private var isLoading: Bool = false
    @State private var errorText: String?

    @State private var toEnSession: TranslationSession?
    @State private var fromEnSession: TranslationSession?

    private let toEnConfig = AppleTranslator.makeForwardConfiguration(userLanguage: .japanese)
    private let fromEnConfig = AppleTranslator.makeReverseConfiguration(userLanguage: .japanese)

    init() {
        let llm = FoundationModelsAdapter(instructions: "Be concise. Reply in plain text.")
        let bridge = LLMBridge(llm: llm, userLanguage: .japanese)
        _bridge = State(initialValue: bridge)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    statusBanner
                    inputSection
                    modePicker
                    runButton
                    errorView
                    outputSection
                }
                .padding()
            }
            .navigationTitle("LLMBridge")
            .translationTask(toEnConfig) { session in
                toEnSession = session
                refreshTranslator()
            }
            .translationTask(fromEnConfig) { session in
                fromEnSession = session
                refreshTranslator()
            }
        }
    }

    private var translatorReady: Bool {
        toEnSession != nil && fromEnSession != nil
    }

    @ViewBuilder
    private var statusBanner: some View {
        if !translatorReady {
            Label("翻訳セッションを準備中…", systemImage: "hourglass")
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.yellow.opacity(0.15))
                .clipShape(.rect(cornerRadius: 8))
        } else {
            Label("準備完了", systemImage: "checkmark.circle")
                .foregroundStyle(.green)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.green.opacity(0.1))
                .clipShape(.rect(cornerRadius: 8))
        }
    }

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("入力（日本語）").font(.headline)
            TextField("質問", text: $input, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(3...8)
        }
    }

    private var modePicker: some View {
        Picker("モード", selection: $mode) {
            ForEach(Mode.allCases) { m in
                Text(m.rawValue).tag(m)
            }
        }
        .pickerStyle(.segmented)
    }

    private var runButton: some View {
        Button {
            Task { await run() }
        } label: {
            HStack {
                if isLoading { ProgressView().scaleEffect(0.8) }
                Text(isLoading ? "実行中..." : "送信")
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isLoading || !translatorReady || input.isEmpty)
    }

    @ViewBuilder
    private var errorView: some View {
        if let errorText {
            Label(errorText, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
                .font(.callout)
                .padding(8)
                .background(.red.opacity(0.1))
                .clipShape(.rect(cornerRadius: 8))
        }
    }

    private var outputSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("出力").font(.headline)
            Text(output.isEmpty ? "（ここに結果が出ます）" : output)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(.gray.opacity(0.1))
                .clipShape(.rect(cornerRadius: 8))
                .textSelection(.enabled)
        }
    }

    private func refreshTranslator() {
        guard let toEn = toEnSession, let fromEn = fromEnSession else { return }
        bridge.setTranslator(AppleTranslator(
            userLanguage: .japanese,
            toEnglish: toEn,
            fromEnglish: fromEn
        ))
    }

    private func run() async {
        isLoading = true
        errorText = nil
        output = ""
        defer { isLoading = false }

        do {
            switch mode {
            case .complete:
                output = try await bridge.complete(input)
            case .stream:
                for try await chunk in bridge.stream(input) {
                    output += chunk
                }
            case .json:
                output = try await bridge.complete(
                    input,
                    options: BridgeOptions(
                        translateOutput: false,
                        outputFormat: .json
                    )
                )
            }
        } catch {
            errorText = error.localizedDescription
        }
    }
}

#Preview {
    ContentView()
}
