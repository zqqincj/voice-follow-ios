import SwiftUI

struct EditScriptView: View {
    @ObservedObject var store: ScriptStore
    var existingScript: ScriptItem?

    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var content: String = ""

    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏（高度还原截图排版）
            HStack {
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.primary)
                }
                Spacer()
                Text(existingScript == nil ? "创建台词" : "修改台词")
                    .font(.system(size: 18, weight: .bold))
                Spacer()
                Button("保存") {
                    saveAction()
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.blue)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 提词标题
                    VStack(alignment: .leading, spacing: 8) {
                        Text("提词标题")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)

                        TextField("请输入提词标题", text: $title)
                            .font(.system(size: 16))
                            .padding(12)
                            .background(Color(uiColor: .secondarySystemBackground))
                            .cornerRadius(8)
                    }

                    // 提词内容
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(contentInfoString)
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)

                            Spacer()

                            Button(action: {
                                // 语音输入快捷模拟
                                content += "（语音输入测试文字...）"
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "mic.fill")
                                    Text("语音输入")
                                }
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.blue)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(12)
                            }
                        }

                        ZStack(alignment: .topLeading) {
                            if content.isEmpty {
                                Text("请输入提词台提词内容")
                                    .foregroundColor(Color(uiColor: .placeholderText))
                                    .padding(.top, 12)
                                    .padding(.leading, 12)
                            }

                            TextEditor(text: $content)
                                .font(.system(size: 16))
                                .frame(minHeight: 300)
                                .padding(4)
                                .background(Color.clear)
                        }
                        .background(Color(uiColor: .secondarySystemBackground))
                        .cornerRadius(8)
                    }
                }
                .padding(16)
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            if let existing = existingScript {
                title = existing.title
                content = existing.content
            }
        }
    }

    private var contentInfoString: String {
        let temp = ScriptItem(title: title, content: content)
        return "提词内容 (\(temp.characterCount)个字/录 \(temp.estimatedDurationString))"
    }

    private func saveAction() {
        if let existing = existingScript {
            store.updateScript(existing, title: title, content: content)
        } else {
            store.addScript(title: title, content: content)
        }
        dismiss()
    }
}
