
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

    @FocusState private var editorFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {

                // 文案输入区域
                VStack(alignment: .leading, spacing: 8) {
                    Text("输入提词文案")
                        .font(.headline)

                    TextEditor(text: $inputText)
                        .frame(height: 130)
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

                // 字号调节
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("提词字号")
                            .font(.headline)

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

                // 提词显示区域
                HStack {
                    Text("提词区域")
                        .font(.headline)

                    Spacer()

                    Button {
                        // 回到提词开头
                        NotificationCenter.default.post(
                            name: .teleprompterScrollToTop,
                            object: nil
                        )
                    } label: {
                        Label("回到开头", systemImage: "arrow.up.to.line")
                    }
                    .font(.subheadline)
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading) {
                            Color.clear
                                .frame(height: 1)
                                .id("top")

                            if displayText.isEmpty {
                                Text("请先输入文案，然后点击载入文案")
                                    .foregroundColor(.secondary)
                                    .font(.body)
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 50)
                            } else {
                                Text(displayText)
                                    .font(.system(size: fontSize))
                                    .lineSpacing(12)
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 12)
                            }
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
