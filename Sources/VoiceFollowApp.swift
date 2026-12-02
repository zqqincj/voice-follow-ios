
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

    @StateObject private var speech = SpeechRecognizer()

    @FocusState private var editorFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {

                VStack(alignment: .leading, spacing: 8) {
                    Text("输入提词文案")
                        .font(.headline)

                    TextEditor(text: $inputText)
                        .frame(height: 120)
                        .padding(6)
                        .background(Color.gray.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .focused($editorFocused)

                    HStack {
                        Button {
                            displayText = inputText
                            editorFocused = false
                        } label: {
                            Label("载入文案", systemImage: "doc.text")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            inputText = ""
                            displayText = ""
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
                        NotificationCenter.default.post(
                            name: .teleprompterScrollToTop,
                            object: nil
                        )
                    }
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading) {
                            Color.clear
                                .frame(height: 1)
                                .id("top")

                            Text(displayText.isEmpty
                                 ? "请先输入文案，然后点击载入文案"
                                 : displayText)
                                .font(.system(size: fontSize))
                                .lineSpacing(12)
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 12)
                        }
                        .padding(.horizontal, 14)
                    }
                    .background(Color.gray.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .onReceive(
                        NotificationCenter.default.publisher(
                            for: .teleprompterScrollToTop
                        )
                    ) { _ in
                        withAnimation {
                            proxy.scrollTo("top", anchor: .top)
                        }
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
                            Label("开始识别", systemImage: "mic.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(speech.isRecording)

                        Button {
                            speech.stopRecording()
                        } label: {
                            Label("停止识别", systemImage: "stop.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!speech.isRecording)
                    }

                    Text("识别结果：\(speech.transcript)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(3)
                }
            }
            .padding()
            .navigationTitle("声随提词")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

extension Notification.Name {
    static let teleprompterScrollToTop =
        Notification.Name("teleprompterScrollToTop")
}
