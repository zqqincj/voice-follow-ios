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
    @StateObject private var pip = PictureInPictureController()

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

    // 将全局识别光标换算为当前行的原始字符位置
    private func rawIndex(
        forNormalizedOffset offset: Int,
        in text: String
    ) -> String.Index {
        let ignored = Set(
            "，。！？、；：,.!?;:“”\"'‘’（）()【】[]—…·"
        )

        var count = 0

        for index in text.indices {
            let character = text[index]

            if !character.isWhitespace && !ignored.contains(character) {
                if count >= offset {
                    return index
                }

                count += 1
            }
        }

        return text.endIndex
    }

    // 已读文字逐字变灰，光标所在字符单独标记，未读文字保持正常
    private func styledLine(
        _ line: String,
        at lineIndex: Int
    ) -> AttributedString {
        let precedingCount = scriptLines.prefix(lineIndex)
            .reduce(0) { $0 + normalizedCount($1) }

        let localCursor = max(
            0,
            min(
                normalizedCount(line),
                engine.cursor - precedingCount
            )
        )

        let splitIndex = rawIndex(
            forNormalizedOffset: localCursor,
            in: line
        )

        var result = AttributedString()

        var readText = AttributedString(String(line[..<splitIndex]))
        readText.foregroundColor = .secondary
        result.append(readText)

        guard splitIndex < line.endIndex else {
            return result
        }

        let currentEnd = line.index(after: splitIndex)

        var currentText = AttributedString(
            String(line[splitIndex..<currentEnd])
        )
        currentText.foregroundColor = .blue
        result.append(currentText)

        var upcomingText = AttributedString(String(line[currentEnd...]))
        upcomingText.foregroundColor = .primary
        result.append(upcomingText)

        return result
    }

    // 获取当前阅读位置之后的提词内容
    private func currentPromptText() -> String {
        guard !displayText.isEmpty else { return "" }

        let ignored = Set(
            "，。！？、；：,.!?;:“”\"'‘’（）()【】[]—…·"
        )

        var position = 0

        for index in displayText.indices {
            let character = displayText[index]

            if !character.isWhitespace && !ignored.contains(character) {
                if position >= engine.cursor {
                    return String(displayText[index...])
                }

                position += 1
            }
        }

        return String(displayText.suffix(500))
    }

    private func loadScript() {
        displayText = inputText
        engine.loadScript(inputText)

        speech.transcript = ""
        lastScrolledLine = -1
        editorFocused = false

        pip.updateText(currentPromptText())
    }

    private func clearAll() {
        speech.stopRecording()
        pip.stop()

        inputText = ""
        displayText = ""

        engine.reset()

        speech.transcript = ""
        lastScrolledLine = -1
        editorFocused = false
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in

                let promptHeight = min(
                    max(geometry.size.height * 0.36, 220),
                    340
                )

                ScrollView {
                    VStack(spacing: 14) {

                        // 文案输入
                        VStack(alignment: .leading, spacing: 8) {
                            Text("输入提词文案")
                                .font(.headline)

                            TextEditor(text: $inputText)
                                .frame(height: 110)
                                .padding(6)
                                .background(Color.gray.opacity(0.08))
                                .clipShape(
                                    RoundedRectangle(cornerRadius: 10)
                                )
                                .focused($editorFocused)

                            HStack {
                                Button(action: loadScript) {
                                    Label(
                                        "载入文案",
                                        systemImage: "doc.text"
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)

                                Button(action: clearAll) {
                                    Label(
                                        "清空",
                                        systemImage: "trash"
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                            }
                        }

                        Divider()

                        // 字号调整
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("提词字号")

                                Spacer()

                                Text("\(Int(fontSize))")
                                    .foregroundColor(.secondary)
                            }

                            Slider(
                                value: $fontSize,
                                in: 20...50,
                                step: 1
                            )
                        }

                        // 提词区域标题
                        HStack {
                            Text("提词区域")
                                .font(.headline)

                            Spacer()

                            Button("回到开头") {
                                engine.reset()
                                lastScrolledLine = -1
                                pip.updateText(currentPromptText())
                            }
                        }

                        // 提词显示区域
                        ScrollViewReader { proxy in
                            ScrollView {
                                LazyVStack(
                                    alignment: .leading,
                                    spacing: 12
                                ) {
                                    if displayText.isEmpty {
                                        Text(
                                            "请先输入文案，然后点击载入文案"
                                        )
                                        .foregroundColor(.secondary)
                                        .padding(.top, 40)
                                    } else {
                                        ForEach(
                                            Array(
                                                scriptLines.enumerated()
                                            ),
                                            id: \.offset
                                        ) { index, line in

                                            Text(
                                                line.isEmpty
                                                ? AttributedString(" ")
                                                : styledLine(line, at: index)
                                            )
                                                .font(
                                                    .system(size: fontSize)
                                                )
                                                .lineSpacing(12)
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
                            .frame(height: promptHeight)
                            .background(Color.gray.opacity(0.06))
                            .clipShape(
                                RoundedRectangle(cornerRadius: 12)
                            )

                            .onChange(of: speech.transcript) {
                                newTranscript in

                                guard !displayText.isEmpty else {
                                    return
                                }

                                var updatedEngine = engine

                                if updatedEngine.locate(
                                    transcript: newTranscript
                                ) {
                                    engine = updatedEngine

                                    let targetLine = currentLineIndex

                                    if targetLine != lastScrolledLine {
                                        lastScrolledLine = targetLine

                                        withAnimation(
                                            .easeInOut(duration: 0.25)
                                        ) {
                                            proxy.scrollTo(
                                                targetLine,
                                                anchor: .center
                                            )
                                        }
                                    }

                                    pip.updateText(currentPromptText())
                                }
                            }

                            .onChange(of: engine.cursor) { _ in
                                pip.updateText(currentPromptText())
                            }

                            .onChange(of: displayText) { _ in
                                proxy.scrollTo(0, anchor: .top)
                            }
                        }

                        Divider()

                        // 语音识别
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
                                    editorFocused = false
                                    speech.startRecording()
                                } label: {
                                    Label(
                                        "开始跟读",
                                        systemImage: "mic.fill"
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(
                                    speech.isRecording || displayText.isEmpty
                                )

                                Button {
                                    editorFocused = false
                                    speech.stopRecording()
                                } label: {
                                    Label(
                                        "停止",
                                        systemImage: "stop.fill"
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                .disabled(!speech.isRecording)
                            }

                            Text("识别结果：\(speech.transcript)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                                .frame(
                                    maxWidth: .infinity,
                                    alignment: .leading
                                )
                        }

                        Divider()

                        // 原生画中画
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("悬浮提词")
                                    .font(.headline)

                                Spacer()

                                Text(pip.statusMessage)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            // 让画中画样本缓冲层实际处于屏幕视图层级中
                            SampleBufferDisplayView(controller: pip)
                                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                                .frame(maxWidth: .infinity)
                                .background(Color.black)
                                .clipShape(
                                    RoundedRectangle(cornerRadius: 10)
                                )

                            HStack {
                                Button {
                                    editorFocused = false
                                    pip.start(
                                        text: currentPromptText()
                                    )
                                } label: {
                                    Label(
                                        "开启悬浮窗",
                                        systemImage: "pip"
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(
                                    displayText.isEmpty || pip.isActive
                                )

                                Button {
                                    editorFocused = false
                                    pip.stop()
                                } label: {
                                    Label(
                                        "关闭悬浮窗",
                                        systemImage: "xmark"
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                .disabled(!pip.isActive)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: geometry.size.height,
                        alignment: .top
                    )
                }
                .scrollDismissesKeyboard(.interactively)
                .background(Color(uiColor: .systemBackground))
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("声随提词")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()

                    Button("收起键盘") {
                        editorFocused = false
                    }
                }
            }
        }
        .background(
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()
        )
    }
}
