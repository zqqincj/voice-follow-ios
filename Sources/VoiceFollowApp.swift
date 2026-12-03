import SwiftUI

@main
struct VoiceFollowApp: App {
    @StateObject private var scriptStore = ScriptStore()

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView(store: scriptStore)
                    .tabItem {
                        Label("首页", systemImage: "rectangle.stack")
                    }

                TutorialsView()
                    .tabItem {
                        Label("教程", systemImage: "book.fill")
                    }

                ToolsView()
                    .tabItem {
                        Label("工具", systemImage: "square.grid.2x2.fill")
                    }

                ProfileView()
                    .tabItem {
                        Label("我的", systemImage: "person.fill")
                    }
            }
            .accentColor(.blue)
        }
    }
}

