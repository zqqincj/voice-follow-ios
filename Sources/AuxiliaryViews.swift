import SwiftUI

struct TutorialsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("新手必看") {
                    Label("如何进行语音跟随提词", systemImage: "play.rectangle.fill")
                    Label("录制模式拍摄技巧与调光", systemImage: "camera.fill")
                    Label("悬浮窗画中画权限开启指南", systemImage: "pip")
                }
                Section("常见问题") {
                    Label("为什么麦克风识别无反应？", systemImage: "questionmark.circle.fill")
                    Label("如何导出录制好的视频？", systemImage: "square.and.arrow.up.fill")
                }
            }
            .navigationTitle("教程")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ToolsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("高效创作工具") {
                    Label("AI 文案润色与扩写", systemImage: "wand.and.stars")
                    Label("语音提取文字 (ASR)", systemImage: "mic.badge.plus")
                    Label("台词字数与语速精算", systemImage: "gauge")
                }
            }
            .navigationTitle("工具")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ProfileView: View {
    var body: some View {
        NavigationStack {
            List {
                HStack(spacing: 16) {
                    Circle()
                        .fill(Color.blue.opacity(0.2))
                        .frame(width: 60, height: 60)
                        .overlay(
                            Image(systemName: "person.fill")
                                .font(.system(size: 28))
                                .foregroundColor(.blue)
                        )

                    VStack(alignment: .leading, spacing: 4) {
                        Text("声随用户")
                            .font(.system(size: 18, weight: .bold))
                        Text("ID: 8829102")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 8)

                Section {
                    Label("VIP 会员尊享特权", systemImage: "crown.fill")
                        .foregroundColor(.orange)
                    Label("云端备份与恢复", systemImage: "icloud.fill")
                }

                Section {
                    Label("通用设置", systemImage: "gear")
                    Label("关于我们", systemImage: "info.circle")
                    Label("隐私政策与服务条款", systemImage: "doc.text.fill")
                }
            }
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
