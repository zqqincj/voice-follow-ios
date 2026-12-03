
import SwiftUI

struct HomeView: View {
    @ObservedObject var store: ScriptStore

    @State private var searchText: String = ""
    @State private var showCreateMenu: Bool = false
    @State private var navigateToEdit: Bool = false
    @State private var selectedScriptForEdit: ScriptItem? = nil

    @State private var showModeSelector: Bool = false
    @State private var selectedScriptForPrompt: ScriptItem? = nil
    @State private var activeMode: TeleprompterMode = .recording
    @State private var navigateToPlay: Bool = false

    private var filteredScripts: [ScriptItem] {
        if searchText.isEmpty {
            return store.scripts
        }

        return store.scripts.filter {
            $0.title.localizedStandardContains(searchText) ||
            $0.content.localizedStandardContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("录制提词器")
                                .font(.system(size: 22, weight: .bold))

                            Spacer()

                            Button(action: {}) {
                                HStack(spacing: 4) {
                                    Image(systemName: "crown.fill")
                                        .font(.system(size: 12))

                                    Text("VIP")
                                        .font(.system(size: 12, weight: .bold))
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.yellow.opacity(0.2))
                                .foregroundColor(.orange)
                                .cornerRadius(12)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)

                        HStack(spacing: 8) {
                            TextField("输入关键字", text: $searchText)
                                .font(.system(size: 15))

                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(uiColor: .secondarySystemBackground))
                        .cornerRadius(8)
                        .padding(.horizontal, 16)
                    }
                    .padding(.bottom, 8)
                    .background(Color(uiColor: .systemBackground))

                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredScripts) { script in
                                ScriptCardView(
                                    script: script,
                                    onEdit: {
                                        selectedScriptForEdit = script
                                        navigateToEdit = true
                                    },
                                    onDelete: {
                                        store.deleteScript(script)
                                    },
                                    onStartPrompt: {
                                        selectedScriptForPrompt = script
                                        showModeSelector = true
                                    }
                                )
                            }
                        }
                        .padding(16)
                        .padding(.bottom, 80)
                    }
                    .background(Color(uiColor: .systemGroupedBackground))
                }

                Button(action: {
                    showCreateMenu = true
                }) {
                    Image(systemName: "plus")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 56, height: 56)
                        .background(Color.blue)
                        .clipShape(Circle())
                        .shadow(
                            color: Color.blue.opacity(0.4),
                            radius: 6,
                            x: 0,
                            y: 4
                        )
                }
                .padding(20)
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showCreateMenu) {
                CreateMenuView(store: store)
                    .presentationDetents([.height(300)])
            }
            .sheet(isPresented: $showModeSelector) {
                if let script = selectedScriptForPrompt {
                    ModeSelectorSheet(
                        script: script,
                        onSelectMode: { mode in
                            activeMode = mode
                            showModeSelector = false
                            navigateToPlay = true
                        }
                    )
                    .presentationDetents([.height(300)])
                }
            }
            .navigationDestination(isPresented: $navigateToEdit) {
                EditScriptView(
                    store: store,
                    existingScript: selectedScriptForEdit
                )
            }
            .navigationDestination(isPresented: $navigateToPlay) {
                if let script = selectedScriptForPrompt {
                    TeleprompterPlayView(
                        script: script,
                        mode: activeMode
                    )
                }
            }
        }
    }
}

// MARK: - 文稿卡片

struct ScriptCardView: View {
    let script: ScriptItem
    var onEdit: () -> Void
    var onDelete: () -> Void
    var onStartPrompt: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Text(script.title)
                    .font(.system(size: 17, weight: .bold))
                    .lineLimit(1)

                Spacer()

                Menu {
                    Button(action: onEdit) {
                        Label("编辑", systemImage: "pencil")
                    }

                    Button(role: .destructive, action: onDelete) {
                        Label("删除", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.secondary)
                        .padding(6)
                }
            }

            Text(script.previewText)
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .lineLimit(2)
                .lineSpacing(4)

            HStack(alignment: .center) {
                Text(
                    "\(script.formattedDateString)# \(script.characterCount)个字/录 \(script.estimatedDurationString)"
                )
                .font(.system(size: 12))
                .foregroundColor(.secondary)

                Spacer()

                Button(action: onStartPrompt) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.circle.fill")
                        Text("开始提词")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color.blue)
                    .cornerRadius(16)
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .systemBackground))
        .cornerRadius(12)
        .shadow(
            color: Color.black.opacity(0.03),
            radius: 4,
            x: 0,
            y: 2
        )
    }
}

// MARK: - 创建菜单

struct CreateMenuView: View {
    @ObservedObject var store: ScriptStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Text("创建选项")
                    .font(.system(size: 16, weight: .bold))

                Spacer()

                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "xmark")
                        .foregroundColor(.secondary)
                }
            }

            HStack(spacing: 24) {
                menuItem(
                    icon: "doc.text.fill",
                    color: .blue,
                    title: "创建文稿"
                ) {
                    dismiss()
                }

                menuItem(
                    icon: "folder.fill",
                    color: .orange,
                    title: "创建文件夹"
                ) {}

                menuItem(
                    icon: "square.and.arrow.down.fill",
                    color: .green,
                    title: "导入文档"
                ) {}

                menuItem(
                    icon: "mic.fill",
                    color: .red,
                    title: "语音转文稿",
                    badge: "VIP"
                ) {}
            }

            HStack(spacing: 24) {
                menuItem(
                    icon: "photo.fill",
                    color: .pink,
                    title: "图片转文稿",
                    badge: "VIP"
                ) {}

                Spacer()
                Spacer()
                Spacer()
            }

            Spacer()
        }
        .padding(20)
        .background(Color(uiColor: .systemBackground))
    }

    private func menuItem(
        icon: String,
        color: Color,
        title: String,
        badge: String? = nil,
        action: @escaping () -> Void = {}
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(color)
                        .frame(width: 50, height: 50)
                        .overlay(
                            Image(systemName: icon)
                                .font(.system(size: 22))
                                .foregroundColor(.white)
                        )

                    if let badge {
                        Text(badge)
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Color.yellow)
                            .foregroundColor(.black)
                            .cornerRadius(4)
                            .offset(x: 4, y: -4)
                    }
                }

                Text(title)
                    .font(.system(size: 12))
                    .foregroundColor(.primary)
            }
        }
    }
}

// MARK: - 提词模式选择

struct ModeSelectorSheet: View {
    let script: ScriptItem
    var onSelectMode: (TeleprompterMode) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("提词模式")
                    .font(.system(size: 16, weight: .bold))

                Spacer()

                Button("取消") {
                    dismiss()
                }
                .foregroundColor(.secondary)
            }
            .padding(16)

            Divider()

            VStack(spacing: 0) {
                modeRow(
                    icon: "circle.circle",
                    title: "录制模式",
                    isSelected: true
                ) {
                    onSelectMode(.recording)
                }

                Divider()
                    .padding(.leading, 50)

                modeRow(
                    icon: "doc.text",
                    title: "提词板模式",
                    isSelected: false
                ) {
                    onSelectMode(.board)
                }

                Divider()
                    .padding(.leading, 50)

                modeRow(
                    icon: "pip",
                    title: "悬浮窗",
                    isSelected: false
                ) {
                    onSelectMode(.floating)
                }
            }
            .padding(.vertical, 8)

            Spacer()
        }
        .background(Color(uiColor: .systemBackground))
    }

    private func modeRow(
        icon: String,
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(.blue)
                    .frame(width: 24)

                Text(title)
                    .font(.system(size: 16))
                    .foregroundColor(.primary)

                Spacer()

                Image(
                    systemName: isSelected
                        ? "largecircle.fill.circle"
                        : "circle"
                )
                .font(.system(size: 20))
                .foregroundColor(isSelected ? .blue : .gray)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
    }
}
