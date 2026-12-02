
import Foundation

/// 原生文字定位引擎
/// 根据原网页 1.0.3 的 locate() 算法迁移
struct TeleprompterEngine {

    // MARK: - 文案与当前位置

    private(set) var scriptText = ""
    private(set) var normalizedText: [Character] = []

    private(set) var cursor = 0
    private(set) var readDirection = 1

    // MARK: - 跳转保护

    private var pendingJump: Int?
    private var pendingJumpCount = 0
    private var pendingJumpDirection = 0

    // MARK: - 文案载入

    mutating func loadScript(_ text: String) {
        scriptText = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        normalizedText = Self.normalize(scriptText)

        cursor = 0
        readDirection = 1
        clearPendingJump()
    }

    // MARK: - 回到开头

    mutating func reset() {
        cursor = 0
        readDirection = 1
        clearPendingJump()
    }

    // MARK: - 文字清洗

    private static func normalize(_ text: String) -> [Character] {
        let ignoredCharacters = Set(
            "，。！？、；：,.!?;:“”\"'‘’（）()【】[]—…·"
        )

        return Array(
            text.lowercased().filter {
                !$0.isWhitespace &&
                !ignoredCharacters.contains($0)
            }
        )
    }

    // MARK: - 清除待确认跳转

    private mutating func clearPendingJump() {
        pendingJump = nil
        pendingJumpCount = 0
        pendingJumpDirection = 0
    }

    // MARK: - 核心定位算法

    /// transcript：当前语音识别得到的完整文字
    /// sensitivity：跟随灵敏度，默认 7
    /// 返回 true 表示光标发生了有效更新

    mutating func locate(
        transcript: String,
        sensitivity: Int = 7
    ) -> Bool {

        let recognized = Self.normalize(transcript)

        guard !recognized.isEmpty,
              !normalizedText.isEmpty else {
            return false
        }

        let minLength = sensitivity

        var found = -1
        var matched = 0

        // 从识别结果末尾开始寻找匹配
        let maxLength = min(14, recognized.count)

        if maxLength < max(3, minLength) {
            return false
        }

        for length in stride(
            from: maxLength,
            through: max(3, minLength),
            by: -1
        ) {

            let needle = Array(recognized.suffix(length))

            var candidate = -1
            var bestDistance = Int.max

            if normalizedText.count >= length {

                for position in 0...(normalizedText.count - length) {

                    let segment = Array(
                        normalizedText[position..<(position + length)]
                    )

                    if segment == needle {

                        let distance = abs(
                            (position + length) - cursor
                        )

                        if distance < bestDistance {
                            bestDistance = distance
                            candidate = position
                        }
                    }
                }
            }

            if candidate >= 0 {
                found = candidate
                matched = length
                break
            }
        }

        guard found >= 0 else {
            return false
        }

        let rawNextCursor = (
            found + matched < cursor
        ) ? found : found + matched

        let nextCursor = max(
            0,
            min(normalizedText.count, rawNextCursor)
        )

        // 大幅跳转保护阈值
        let jumpLimit = max(
            36,
            min(
                72,
                Int(
                    (Double(normalizedText.count) * 0.045)
                        .rounded()
                )
            )
        )

        let direction = nextCursor < cursor ? -1 : 1

        if abs(nextCursor - cursor) > jumpLimit {

            if direction < 0 {

                // 连续反向移动时允许一定的位置变化
                let continuesBackward =
                    pendingJump != nil &&
                    pendingJumpDirection == -1 &&
                    nextCursor <= pendingJump! + 30 &&
                    nextCursor >= pendingJump! - 60

                if continuesBackward {
                    pendingJumpCount += 1
                } else {
                    pendingJump = nextCursor
                    pendingJumpCount = 1
                    pendingJumpDirection = -1
                }

                // 反向跳转需要连续确认两次
                if pendingJumpCount < 2 {
                    return false
                }

            } else {

                // 正向大幅跳转要求重复命中相近位置
                let repeats =
                    pendingJump != nil &&
                    pendingJumpDirection == 1 &&
                    abs(nextCursor - pendingJump!) <= 8

                if repeats {
                    pendingJumpCount += 1
                } else {
                    pendingJump = nextCursor
                    pendingJumpCount = 1
                    pendingJumpDirection = 1
                }

                // 正向跳转需要连续确认三次
                if pendingJumpCount < 3 {
                    return false
                }
            }

        } else {
            clearPendingJump()
        }

        clearPendingJump()

        readDirection = direction
        cursor = nextCursor

        return true
    }
}
