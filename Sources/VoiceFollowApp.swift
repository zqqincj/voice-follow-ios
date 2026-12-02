
import SwiftUI

@main
struct VoiceFollowApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {

    @State private var inputText = ""
    @State private var displayText = ""
    @State private var fontSize: Double = 28

    @State private var engine = TeleprompterEngine()
    @State private var lastScrolledLine = -1

    @StateObject private var speech = SpeechRecognizer()

    @FocusState private var editorFocused: Bool

    private var scriptLines: [String] {
        displayText.components(separatedBy: .newlines)
    }

    private var currentLineIndex: Int {
        var position = 0

        for (index, line) in scriptLines.enumerated() {
            let count = normalizedCount(line)

            if engine.cursor <= position + count {
                return index
            }

            position += count
        }

        return max(0, scriptLines.count - 1)
    }

    private func normalizedCount(_ text: String) -> Int {
        let ignored = Set(
            "，。！？、；：,.!?;:“”\"'‘’（）()【】[]—…·"
        )

        return text.lowercased().filter {
            !$0.isWhitespace && !ignored.contains($0)
        }.count
    }

    private func loadScript() {
        displayText = inputText
        engine.loadScript(inputText)
        speech.transcript = ""
        lastScrolledLine = -1
        editorFocused = false
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {

                VStack(alignment: .leading, spacing: 8) {
                    Text("输入提词文案")
                        .font(.headline)

                    TextEditor(text: $inputText)
                        .frame(height: 110)
                        .padding(6)
                        .background(Color.gray.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .focused($editorFocused)

                    HStack {
                        Button(action: loadScript) {
                            Label("载入文案", systemImage: "doc.text")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            speech.stopRecording()
                            inputText = ""
                            displayText = ""
                            engine.reset()
                            speech.transcript = ""
                            lastScrolledLine = -1
                            editorFocused = false
                        } label: {
                            Label("清空", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("提词字号")
                        Spacer()
                        Text("\(Int(fontSize))")
                            .foregroundColor(.secondary)
                    }

                    Slider(value: $fontSize, in: 20...50, step: 1)
                }

                HStack {
                    Text("提词区域")
                        .font(.headline)

                    Spacer()

                    Button("回到开头") {
                        engine.reset()
                        lastScrolledLine = -1
                    }
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            if displayText.isEmpty {
                                Text("请先输入文案，然后点击载入文案")
                                    .foregroundColor(.secondary)
                                    .padding(.top, 40)
                            } else {
                                ForEach(
                                    Array(scriptLines.enumerated()),
                                    id: \.offset
                                ) { index, line in

                                    Text(line.isEmpty ? " " : line)
                                        .font(.system(size: fontSize))
                                        .lineSpacing(12)
                                        .foregroundColor(
                                            index < currentLineIndex
                                            ? .secondary
                                            : (index == currentLineIndex
                                               ? .blue
                                               : .primary)
                                        )
                                        .frame(
                                            maxWidth: .infinity,
                                            alignment: .leading
                                        )
                                        .id(index)
                                }
                            }
                        }
                        .padding(14)
                    }
                    .background(Color.gray.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .onChange(of: speech.transcript) { newTranscript in
                        guard !displayText.isEmpty else { return }

                        var updatedEngine = engine

                        if updatedEngine.locate(
                            transcript: newTranscript
                        ) {
                            engine = updatedEngine

                            let targetLine = currentLineIndex

                            if targetLine != lastScrolledLine {
                                lastScrolledLine = targetLine

                                withAnimation(.easeInOut(duration: 0.25)) {
                                    proxy.scrollTo(
                                        targetLine,
                                        anchor: .center
                                    )
                                }
                            }
                        }
                    }
                    .onChange(of: displayText) { _ in
                        proxy.scrollTo(0, anchor: .top)
                    }
                }
                .frame(maxHeight: .infinity)

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("语音识别")
                            .font(.headline)

                        Spacer()

                        Text(speech.statusMessage)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Button {
                            speech.startRecording()
                        } label: {
                            Label("开始跟读", systemImage: "mic.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(speech.isRecording || displayText.isEmpty)

                        Button {
                            speech.stopRecording()
                        } label: {
                            Label("停止", systemImage: "stop.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!speech.isRecording)
                    }

                    Text("识别结果：\(speech.transcript)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
            .navigationTitle("声随提词")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
