import Foundation

struct ScriptItem: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var content: String
    var updatedAt: Date = Date()

    var characterCount: Int {
        let ignored = Set("，。！？、；：,.!?;:“”\"'‘’（）()【】[]—…·")
        return content.filter { !$0.isWhitespace && !ignored.contains($0) }.count
    }

    var estimatedDurationString: String {
        // 每分钟 240 字估算
        let totalSeconds = max(1, Int((Double(characterCount) / 240.0) * 60.0))
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var previewText: String {
        content.replacingOccurrences(of: "\n", with: " ")
    }

    var formattedDateString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: updatedAt)
    }
}
