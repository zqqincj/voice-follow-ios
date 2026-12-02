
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
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "text.alignleft")
                .font(.system(size: 56))
                .foregroundColor(.blue)

            Text("声随提词")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("原生 iOS 提词器")
                .font(.title3)
                .foregroundColor(.secondary)

            Text("项目初始化成功")
                .font(.footnote)
                .foregroundColor(.green)
        }
        .padding()
    }
}
