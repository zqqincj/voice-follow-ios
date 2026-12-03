import Foundation
import SwiftUI
import Combine

final class ScriptStore: ObservableObject {
    @Published var scripts: [ScriptItem] = [] {
        didSet {
            save()
        }
    }

    private let saveKey = "saved_scripts_list_v1"

    init() {
        load()
        if scripts.isEmpty {
            // 添加初始默认台词，完美高度还原截图展示
            scripts = [
                ScriptItem(
                    title: "初学站桩应该关注什么",
                    content: "初学站桩，最容易把顺序搞反了。\n很多人还没弄明白怎么站，就开始追求站半小时；身体还没有放松，就开始追求身上发热、发麻那种感觉。\n其实，初学站桩，最应该关注的不是你能站多久，而是你站着的时候，你的心和身体到底在做什么。\n王芗斋老先生的意思，站桩最忌执着于固定形象，使蛮劲。我的体悟是，心静、身松，才是起点。\n先观察一下自己：站着的时候，肩膀是不是抬起来了？腰是不是绷着？膝盖是不是僵硬了？",
                    updatedAt: ISO8601DateFormatter().date(from: "2026-12-01T15:44:00Z") ?? Date()
                ),
                ScriptItem(
                    title: "如何放松",
                    content: "刚开始学习站桩时，首先要练的是让身体松下来。虽然这种放松还是初级层面的“松”，但这一步是必须要去的...",
                    updatedAt: ISO8601DateFormatter().date(from: "2026-06-22T16:01:00Z") ?? Date()
                ),
                ScriptItem(
                    title: "站桩注意力",
                    content: "站桩初学者，注意力应该放在哪里？很多人刚开始站桩时，因为会出现肩酸背痛腿哆嗦，过程实在煎熬，...",
                    updatedAt: ISO8601DateFormatter().date(from: "2026-06-22T16:00:00Z") ?? Date()
                ),
                ScriptItem(
                    title: "四大傻",
                    content: "你每天坚持的养生，可能是在慢性自残。今天说一下养生界最害人的“四大傻”行为，这四个...",
                    updatedAt: ISO8601DateFormatter().date(from: "2026-06-07T16:56:00Z") ?? Date()
                )
            ]
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(scripts) {
            UserDefaults.standard.set(data, forKey: saveKey)
        }
    }

    func load() {
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode([ScriptItem].self, from: data) {
            scripts = decoded
        }
    }

    func addScript(title: String, content: String) {
        let newItem = ScriptItem(
            title: title.isEmpty ? "无标题文稿" : title,
            content: content,
            updatedAt: Date()
        )
        scripts.insert(newItem, at: 0)
    }

    func updateScript(_ item: ScriptItem, title: String, content: String) {
        if let index = scripts.firstIndex(where: { $0.id == item.id }) {
            var updated = scripts[index]
            updated.title = title.isEmpty ? "无标题文稿" : title
            updated.content = content
            updated.updatedAt = Date()
            scripts[index] = updated
        }
    }

    func deleteScript(_ item: ScriptItem) {
        scripts.removeAll { $0.id == item.id }
    }
}
