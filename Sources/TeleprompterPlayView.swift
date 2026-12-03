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

    @StateObject private var pip = PictureInPictureController()
    @State private var engine = TeleprompterEngine()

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
                Text("播放中...")
            } else {
                Text("设置面板...")
            }
    private var setupPanelView: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: { dismiss() }) {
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
                    ZStack {
                        selectedBgColor
                            .cornerRadius(12)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(script.content)
                                .font(.system(size: CGFloat(fontSize) * 0.7))
                                .foregroundColor(selectedFontColor)
                                .lineSpacing(8)
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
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
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                    .padding(.horizontal, 16)

                    VStack(alignment: .leading, spacing: 18) {
                        colorPickerRow(title: "字体颜色", colors: [.black, .gray, .white, .red, .pink, .orange, .yellow], selectedColor: $selectedFontColor)
                        colorPickerRow(title: "背景颜色", colors: [.black, .gray, .white, .red, .pink, .orange, .yellow], selectedColor: $selectedBgColor)
                        sliderRow(title: "字体大小", value: $fontSize, range: 20...50, step: 1, displayValue: "\(Int(fontSize))")
                        sliderRow(title: "播放速度", value: $speed, range: 1...50, step: 1, displayValue: "\(Int(speed))")
                        sliderRow(title: "倒计时", value: Binding(get: { Double(countdown) }, set: { countdown = Int($0) }), range: 0...10, step: 1, displayValue: "\(countdown)")

                        if mode == .floating {
                            HStack {
                                Text("悬浮窗形状").font(.system(size: 15))
                                Spacer()
                                ForEach(["16:9 横", "1:1", "9:16 竖"], id: \.self) { shape in
                                    Button(action: { pipShape = shape }) {
                                        Text(shape)
                                            .font(.system(size: 13, weight: .medium))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(pipShape == shape ? Color.blue : Color.gray.opacity(0.12))
                                            .foregroundColor(pipShape == shape ? .white : .primary)
                                            .cornerRadius(6)
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(uiColor: .secondarySystemBackground))
    private func colorPickerRow(title: String, colors: [Color], selectedColor: Binding<Color>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 15))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(0..<colors.count, id: \.self) { idx in
                        let color = colors[idx]
                        Circle()
                            .fill(color)
                            .frame(width: 28, height: 28)
                            .overlay(Circle().stroke(Color.blue, lineWidth: selectedColor.wrappedValue == color ? 2 : 0))
                            .onTapGesture { selectedColor.wrappedValue = color }
                    }
                }
            }
        }
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double, displayValue: String) -> some View {
        HStack {
            Text(title).font(.system(size: 15)).frame(width: 80, alignment: .leading)
            Slider(value: value, in: range, step: step)
            Text(displayValue).font(.system(size: 15, weight: .medium)).foregroundColor(.secondary).frame(width: 30, alignment: .trailing)
        }
    }

    private var modeTitle: String {
        switch mode {
        case .recording: return "录制提词"
        case .board: return "提词板模式"
        case .floating: return "悬浮提词"
        }
    }

                    .cornerRadius(12)
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 100)
            }
        }
    }

        }
        .navigationBarHidden(isPlaying || isCountingDown)
        .onAppear {
            engine.loadScript(script.content)
            countdownRemaining = countdown
        }
    }
}

enum TeleprompterMode {
    case recording
    case board
    case floating
}
