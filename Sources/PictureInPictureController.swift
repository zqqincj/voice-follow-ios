import SwiftUI
import AVKit
import AVFoundation
import CoreMedia
import CoreVideo
import UIKit

final class PictureInPictureController: NSObject,
    ObservableObject,
    AVPictureInPictureSampleBufferPlaybackDelegate,
    AVPictureInPictureControllerDelegate {

    @Published var isActive = false
    @Published var statusMessage = "画中画待启动"

    // 由 SwiftUI 承载到真实 UIView 图层中
    let displayLayer = AVSampleBufferDisplayLayer()

    private var pipController: AVPictureInPictureController?
    private var frameTimer: Timer?
    private var startRequestID = 0

    private var currentText = ""
    private var isPlaybackPaused = false

    override init() {
        super.init()
        displayLayer.videoGravity = .resizeAspect
    }

    // MARK: - 启动画中画

    func start(text: String) {
        let supported = AVPictureInPictureController.isPictureInPictureSupported()
        print("[PiP_Diag] start(text:) called. supported=\(supported), textCount=\(text.count)")

        guard supported else {
            statusMessage = "当前设备或系统不支持画中画"
            return
        }

        startRequestID += 1
        let requestID = startRequestID

        currentText = text.isEmpty ? "请先载入提词文案" : text
        prepareController()

        print("[PiP_Diag] controller created? \(pipController != nil), displayLayer status=\(displayLayer.status.rawValue), error=\(String(describing: displayLayer.error)), isReady=\(displayLayer.isReadyForMoreMediaData)")

        guard pipController != nil else {
            statusMessage = "画中画初始化失败"
            return
        }

        displayLayer.flushAndRemoveImage()
        enqueueFrame()
        startFrameTimer()

        statusMessage = "正在等待画中画就绪…"
        waitUntilPossible(requestID: requestID, attemptsRemaining: 40)
    }

    // 不再固定等待一秒；等待系统确认画中画源已就绪
    private func waitUntilPossible(
        requestID: Int,
        attemptsRemaining: Int
    ) {
        guard requestID == startRequestID else { return }

        guard let pipController else {
            print("[PiP_Diag] waitUntilPossible: pipController is nil")
            statusMessage = "画中画控制器未初始化"
            stopTimer()
            return
        }

        print("[PiP_Diag] waitUntilPossible: attempts=\(attemptsRemaining), possible=\(pipController.isPictureInPicturePossible), active=\(pipController.isPictureInPictureActive), status=\(displayLayer.status.rawValue), error=\(String(describing: displayLayer.error))")

        if pipController.isPictureInPicturePossible {
            print("[PiP_Diag] waitUntilPossible: isPictureInPicturePossible is TRUE. Calling startPictureInPicture()")
            pipController.startPictureInPicture()
            return
        }

        guard attemptsRemaining > 0 else {
            print("[PiP_Diag] waitUntilPossible: TIMEOUT. attemptsRemaining == 0")
            statusMessage = "画中画仍未就绪，请检查系统画中画设置"
            stopTimer()
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.waitUntilPossible(
                requestID: requestID,
                attemptsRemaining: attemptsRemaining - 1
            )
        }
    }

    // MARK: - 初始化控制器

    private func prepareController() {
        guard pipController == nil else { return }

        let source = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: displayLayer,
            playbackDelegate: self
        )

        let controller = AVPictureInPictureController(
            contentSource: source
        )

        controller.delegate = self
        controller.requiresLinearPlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = false

        pipController = controller
    }

    // MARK: - 更新提词文字

    func updateText(_ text: String) {
        currentText = text
        enqueueFrame()
    }

    // MARK: - 生成画中画画面

    private func enqueueFrame() {
        guard !currentText.isEmpty else { return }
        guard displayLayer.isReadyForMoreMediaData else {
            print("[PiP_Diag] enqueueFrame: displayLayer.isReadyForMoreMediaData is FALSE, skipped.")
            return
        }

        let width = 1280
        let height = 720

        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: height)
        )

        let image = renderer.image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))

            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .left
            paragraph.lineSpacing = 14

            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 54, weight: .medium),
                .foregroundColor: UIColor.white,
                .paragraphStyle: paragraph
            ]

            let text = String(currentText.prefix(500))

            (text as NSString).draw(
                in: CGRect(
                    x: 55,
                    y: 45,
                    width: width - 110,
                    height: height - 90
                ),
                withAttributes: attributes
            )
        }

        guard let cgImage = image.cgImage else { return }

        var pixelBuffer: CVPixelBuffer?

        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary
        ]

        let result = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &pixelBuffer
        )

        guard result == kCVReturnSuccess,
              let pixelBuffer else {
            print("[PiP_Diag] enqueueFrame: CVPixelBufferCreate FAILED.")
            return
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])

        if let address = CVPixelBufferGetBaseAddress(pixelBuffer),
           let context = CGContext(
                data: address,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo:
                    CGBitmapInfo.byteOrder32Little.rawValue |
                    CGImageAlphaInfo.premultipliedFirst.rawValue
           ) {

            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)

            context.draw(
                cgImage,
                in: CGRect(x: 0, y: 0, width: width, height: height)
            )
        }

        CVPixelBufferUnlockBaseAddress(pixelBuffer, [])

        var formatDescription: CMVideoFormatDescription?

        let formatResult = CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescriptionOut: &formatDescription
        )

        guard formatResult == noErr,
              let formatDescription else { return }

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 1),
            presentationTimeStamp: CMTime(
                seconds: CACurrentMediaTime(),
                preferredTimescale: 600
            ),
            decodeTimeStamp: .invalid
        )

        var sampleBuffer: CMSampleBuffer?

        let sampleResult = CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescription: formatDescription,
            sampleTiming: &timing,
            sampleBufferOut: &sampleBuffer
        )

        guard sampleResult == noErr,
              let sampleBuffer else {
            print("[PiP_Diag] enqueueFrame: CMSampleBufferCreateReadyWithImageBuffer FAILED.")
            return
        }

        displayLayer.enqueue(sampleBuffer)
        print("[PiP_Diag] enqueueFrame: successfully enqueued sampleBuffer to displayLayer.")
    }

    // MARK: - 定时刷新画面

    private func startFrameTimer() {
        stopTimer()

        frameTimer = Timer.scheduledTimer(
            withTimeInterval: 1.0,
            repeats: true
        ) { [weak self] _ in
            self?.enqueueFrame()
        }
    }

    private func stopTimer() {
        frameTimer?.invalidate()
        frameTimer = nil
    }

    // MARK: - 停止画中画

    func stop() {
        startRequestID += 1
        stopTimer()

        if let pipController,
           pipController.isPictureInPictureActive {
            pipController.stopPictureInPicture()
        }

        statusMessage = "画中画已停止"
    }

    // MARK: - PiP 播放代理

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        setPlaying playing: Bool
    ) {
        isPlaybackPaused = !playing
    }

    func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> CMTimeRange {
        CMTimeRange(
            start: .zero,
            duration: CMTime(seconds: 3600, preferredTimescale: 600)
        )
    }

    func pictureInPictureControllerIsPlaybackPaused(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> Bool {
        isPlaybackPaused
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {}

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }

    func pictureInPictureControllerShouldProhibitBackgroundAudioPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> Bool {
        false
    }

    // MARK: - PiP 状态

    func pictureInPictureControllerDidStartPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        isActive = true
        statusMessage = "画中画运行中"
        print("[PiP_Diag] PiP did start successfully.")
    }

    func pictureInPictureControllerDidStopPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        isActive = false
        stopTimer()
        statusMessage = "画中画已关闭"
        print("[PiP_Diag] PiP did stop.")
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: Error
    ) {
        isActive = false
        stopTimer()
        statusMessage = "启动失败：" + error.localizedDescription
        print("[PiP_Diag] PiP FAILED to start with error: \(error)")
    }
}

// 将 AVSampleBufferDisplayLayer 放进真实 UIKit 视图层级
struct SampleBufferDisplayView: UIViewRepresentable {
    @ObservedObject var controller: PictureInPictureController

    func makeUIView(context: Context) -> SampleBufferHostView {
        SampleBufferHostView(displayLayer: controller.displayLayer)
    }

    func updateUIView(
        _ uiView: SampleBufferHostView,
        context: Context
    ) {
        uiView.setNeedsLayout()
    }
}

final class SampleBufferHostView: UIView {
    private let sampleDisplayLayer: AVSampleBufferDisplayLayer

    init(displayLayer: AVSampleBufferDisplayLayer) {
        sampleDisplayLayer = displayLayer
        super.init(frame: .zero)

        backgroundColor = .black
        sampleDisplayLayer.removeFromSuperlayer()
        layer.addSublayer(sampleDisplayLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        sampleDisplayLayer.frame = bounds
        print("[PiP_Diag] SampleBufferHostView layoutSubviews: bounds=\(bounds), window=\(String(describing: window)), layerFrame=\(sampleDisplayLayer.frame), superlayerMatch=\(sampleDisplayLayer.superlayer === layer)")
    }
}
