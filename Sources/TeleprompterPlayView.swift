
import SwiftUI
import Photos

struct TeleprompterPlayView: View {
    let script: ScriptItem
    let mode: TeleprompterMode

    @Environment(\.dismiss) private var dismiss

    @State private var selectedFontColor: Color = .white
    @State private var selectedBgColor: Color = .black
    @State private var fontSize: Double = 30
    @State private var speed: Double = 15
    @State private var countdown: Int = 3
    @State private var pipShape: String = "16:9 横"
    @State private var isLandscape: Bool = false
    @State private var aiVoiceControl: Bool = true

    @State private var isCountingDown: Bool = false
    @State private var countdownRemaining: Int = 3
    @State private var isPlaying: Bool = false
    @State private var isPausedByTap: Bool = false

    @StateObject private var cameraVM = CameraViewModel()
    @State private var recordingSeconds: Int = 0
    @State private var timerCancellable: Timer?
    @State private var countdownTimer: Timer?

    @StateObject private var pip = PictureInPictureController()
    @StateObject private var speech = SpeechRecognizer()

    @State private var engine = TeleprompterEngine()

    // MARK: - 主界面与语音定位映射

    private struct ScriptSegment {
        let text: String
        let startIndex: Int
        let endIndex: Int
    }

    private var scriptSegments: [ScriptSegment] {
        let content = script.content
        var segments: [ScriptSegment] = []
        var currentIndex = content.startIndex
        let maxChunkLength = 40

        while currentIndex < content.endIndex {
            let distance = content.distance(from: currentIndex, to: content.endIndex)
            let chunkLength = min(distance, maxChunkLength)
            let endIndex = content.index(currentIndex, offsetBy: chunkLength)

            // 尽量在换行符处断开
            var actualEndIndex = endIndex
            if actualEndIndex < content.endIndex {
                if let newlineRange = content.range(of: "\n", options: [], range: currentIndex..<actualEndIndex) {
                    actualEndIndex = content.index(after: newlineRange.lowerBound)
                }
            }

            let subString = String(content[currentIndex..<actualEndIndex])
            let startOffset = content.distance(from: content.startIndex, to: currentIndex)
            let endOffset = content.distance(from: content.startIndex, to: actualEndIndex)

            segments.append(ScriptSegment(text: subString, startIndex: startOffset, endIndex: endOffset))
            currentIndex = actualEndIndex
        }

        return segments.isEmpty ? [ScriptSegment(text: content, startIndex: 0, endIndex: content.count)] : segments
    }

    private func mappedCharacterIndex(for normalizedCursor: Int) -> Int {
        let content = script.content
        let ignoredCharacters = "，。！？、；：,.!?;:“”\"'‘’（）()【】[]—…·"
        var mapping: [Int] = []
        for (idx, char) in content.enumerated() {
            let lowercasedStr = String(char).lowercased()
            for subChar in lowercasedStr {
                let isIgnored = ignoredCharacters.contains(subChar) ||
                                subChar.isWhitespace ||
                                subChar.isNewline
                if !isIgnored {
                    mapping.append(idx)
                }
            }
        }
        guard normalizedCursor >= 0, normalizedCursor < mapping.count else {
            return content.count
        }
        return mapping[normalizedCursor]
    }

    var body: some View {
        ZStack {
            if isCountingDown {
                Color.black.ignoresSafeArea()

                VStack(spacing: 20) {
                    Text("\(countdownRemaining)")
                        .font(.system(size: 100, weight: .bold))
                        .foregroundColor(.white)

                    Text("准备开始...")
                        .font(.title2)
                        .foregroundColor(.gray)
                }
            } else if isPlaying {
                ZStack {
                    selectedBgColor.ignoresSafeArea()

                    if mode == .recording {
                        CameraPreviewView(cameraVM: cameraVM)
                            .ignoresSafeArea()
                            .onAppear {
                                cameraVM.setupCamera()
                                let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("recording_\(UUID().uuidString).mov")
                                cameraVM.startRecording(to: tempURL)
                            }
                            .onDisappear {
                                cameraVM.stopRecording()
                                cameraVM.stopCamera()
                            }
                    }

                    VStack(spacing: 0) {
                        HStack {
                            Button(action: { stopPlayback() }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 28))
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            Spacer()
                            if mode == .recording {
                                HStack(spacing: 6) {
                                    Circle().fill(Color.red).frame(width: 10, height: 10)
                                    Text(timeFormatted(recordingSeconds))
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.6))
                                .cornerRadius(15)
                            }
                            Spacer()
                            Button(action: {
                                isPausedByTap.toggle()
                                if isPausedByTap {
                                    speech.stopRecording()
                                } else {
                                    speech.startRecording()
                                }
                            }) {
                                Image(systemName: isPausedByTap ? "play.circle.fill" : "pause.circle.fill")
                                    .font(.system(size: 28))
                                    .foregroundColor(.white.opacity(0.8))
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 50)

                        Spacer()

                        ZStack {
                            Rectangle().fill(Color.red).frame(height: 2).zIndex(10)
                            ScrollViewReader { proxy in
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 16) {
                                        Color.clear.frame(height: 150)
                                        ForEach(Array(scriptSegments.enumerated()), id: \.offset) { index, segment in
                                            Text(segment.text)
                                                .font(.system(size: CGFloat(fontSize), weight: .medium))
                                                .foregroundColor(selectedFontColor)
                                                .lineSpacing(16)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .padding(.horizontal, 24)
                                                .id("segment_\(index)")
                                        }
                                        Color.clear.frame(height: 300)
                                    }
                                }
                                .onChange(of: speech.transcript) { newTranscript in
                                    guard !isPausedByTap else { return }
                                    if engine.locate(transcript: newTranscript) {
                                        let targetCursor = max(0, engine.cursor - 1)
                                        let charIdx = mappedCharacterIndex(for: targetCursor)
                                        let targetSegmentIndex = scriptSegments.firstIndex { segment in
                                            charIdx >= segment.startIndex && charIdx < segment.endIndex
                                        } ?? (scriptSegments.count > 0 ? scriptSegments.count - 1 : 0)
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            proxy.scrollTo("segment_\(targetSegmentIndex)", anchor: .top)
                                        }
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: .infinity)

                        if mode == .floating {
                            Button(action: { pip.start(text: script.content) }) {
                                Text("开启桌面悬浮画中画")
                                    .font(.system(size: 14, weight: .bold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                            .padding(.bottom, 10)
                        }

                        HStack(spacing: 20) {
                            Button(action: { fontSize = max(20, fontSize - 2) }) { Text("字号 -").foregroundColor(.white) }
                            Button(action: { fontSize = min(60, fontSize + 2) }) { Text("字号 +").foregroundColor(.white) }
                            Spacer()
                            Button(action: stopPlayback) {
                                Text("结束并保存")
                                    .font(.system(size: 14, weight: .bold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 40)
                    }
                }
                .onAppear {
                    speech.startRecording()
                    if mode == .floating {
                        pip.start(text: script.content)
                    }
                }
                .onDisappear {
                    speech.stopRecording()
                    pip.stop()
                    stopCountdown()
                }
            } else {
                setupPanelView
            }
        }
        .navigationBarHidden(isPlaying || isCountingDown)
        .onAppear {
            engine.loadScript(script.content)
            countdownRemaining = countdown
        }
        .onDisappear {
            stopCountdown()
            speech.stopRecording()
            pip.stop()
        }
    }

    // MARK: - 设置面板

    private var setupPanelView: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.primary)
                }

                Spacer()

                Text(modeTitle)
                    .font(.system(size: 18, weight: .bold))

                Spacer()

                Button("教程") {}
                    .font(.system(size: 15))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {

                    // 文稿预览区域
                    ZStack {
                        selectedBgColor
                            .cornerRadius(12)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(script.content)
                                .font(.system(size: CGFloat(fontSize) * 0.7))
                                .foregroundColor(selectedFontColor)
                                .lineSpacing(8)
                                .padding(16)
                                .frame(
                                    maxWidth: .infinity,
                                    alignment: .leading
                                )
                        }

                        Rectangle()
                            .fill(Color.red)
                            .frame(height: 2)
                            .padding(.horizontal, 8)
                    }
                    .frame(height: 180)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                Color.gray.opacity(0.3),
                                lineWidth: 1
                            )
                    )
                    .padding(.horizontal, 16)

                    // 参数设置区域
                    VStack(alignment: .leading, spacing: 18) {

                        colorPickerRow(
                            title: "字体颜色",
                            colors: [
                                .black, .gray, .white,
                                .red, .pink, .orange, .yellow
                            ],
                            selectedColor: $selectedFontColor
                        )

                        colorPickerRow(
                            title: "背景颜色",
                            colors: [
                                .black, .gray, .white,
                                .red, .pink, .orange, .yellow
                            ],
                            selectedColor: $selectedBgColor
                        )

                        sliderRow(
                            title: "字体大小",
                            value: $fontSize,
                            range: 20...50,
                            step: 1,
                            displayValue: "\(Int(fontSize))"
                        )

                        sliderRow(
                            title: "播放速度",
                            value: $speed,
                            range: 1...50,
                            step: 1,
                            displayValue: "\(Int(speed))"
                        )

                        sliderRow(
                            title: "倒计时",
                            value: Binding(
                                get: { Double(countdown) },
                                set: { countdown = Int($0) }
                            ),
                            range: 0...10,
                            step: 1,
                            displayValue: "\(countdown)"
                        )

                        // 悬浮窗形状
                        if mode == .floating {
                            HStack {
                                Text("悬浮窗形状")
                                    .font(.system(size: 15))

                                Spacer()

                                ForEach(
                                    ["16:9 横", "1:1", "9:16 竖"],
                                    id: \.self
                                ) { shape in
                                    Button(action: {
                                        pipShape = shape
                                    }) {
                                        Text(shape)
                                            .font(
                                                .system(
                                                    size: 13,
                                                    weight: .medium
                                                )
                                            )
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(
                                                pipShape == shape
                                                    ? Color.blue
                                                    : Color.gray.opacity(0.12)
                                            )
                                            .foregroundColor(
                                                pipShape == shape
                                                    ? .white
                                                    : .primary
                                            )
                                            .cornerRadius(6)
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                    .background(
                        Color(uiColor: .secondarySystemBackground)
                    )
                    .cornerRadius(12)
                    .padding(.horizontal, 16)
                }
            }

            // 开始按钮
            VStack {
                Spacer()
                Button(action: {
                    startAction()
                }) {
                    Text(mode == .recording ? "开始录制" : "开始提词")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.blue)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
        }
    }

    // MARK: - 模式标题

    private var modeTitle: String {
        switch mode {
        case .recording:
            return "录制提词"

        case .board:
            return "提词板"

        case .floating:
            return "悬浮提词"
        }
    }

    // MARK: - 颜色选择器

    private func colorPickerRow(
        title: String,
        colors: [Color],
        selectedColor: Binding<Color>
    ) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 15))

            Spacer()

            ForEach(colors.indices, id: \.self) { index in
                let color = colors[index]

                Button(action: {
                    selectedColor.wrappedValue = color
                }) {
                    Circle()
                        .fill(color)
                        .frame(width: 25, height: 25)
                        .overlay(
                            Circle()
                                .stroke(
                                    Color.gray.opacity(0.5),
                                    lineWidth: 1
                                )
                        )
                        .overlay(
                            Circle()
                                .stroke(
                                    selectedColor.wrappedValue == color
                                        ? Color.blue
                                        : Color.clear,
                                    lineWidth: 3
                                )
                                .padding(-3)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 滑动设置条

    private func sliderRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        displayValue: String
    ) -> some View {
        VStack(spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 15))

                Spacer()

                Text(displayValue)
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }

            Slider(
                value: value,
                in: range,
                step: step
            )
        }
    }
    private func timeFormatted(_ totalSeconds: Int) -> String {
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private func startAction() {
        if countdown > 0 {
            countdownRemaining = countdown
            isCountingDown = true
            startCountdown()
        } else {
            isPlaying = true
        }
    }

    private func startCountdown() {
        stopCountdown()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [self] _ in
            if countdownRemaining > 1 {
                countdownRemaining -= 1
            } else {
                stopCountdown()
                isCountingDown = false
                isPlaying = true
            }
        }
    }

    private func stopCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    private func stopPlayback() {
        isPlaying = false
        isCountingDown = false
        timerCancellable?.invalidate()
        if mode == .recording {
            cameraVM.stopRecording()
            cameraVM.stopCamera()
            if let url = cameraVM.recordedVideoURL {
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                }, completionHandler: { success, error in
                    print("Video saved to photos: \(success), error: \(String(describing: error))")
                })
            }
        }
        if mode == .floating {
            pip.stop()
        }
        dismiss()
    }

}

// MARK: - 提词模式

enum TeleprompterMode {
    case recording
    case board
    case floating
}
