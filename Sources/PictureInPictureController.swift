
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

    private let displayLayer = AVSampleBufferDisplayLayer()
    private var pipController: AVPictureInPictureController?
    private var frameTimer: Timer?

    private var currentText = ""
    private var isPlaybackPaused = false

    override init() {
        super.init()

        displayLayer.videoGravity = .resizeAspect
    }

    // MARK: - 启动画中画

    func start(text: String) {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            statusMessage = "当前设备不支持画中画"
            return
        }

        currentText = text
        prepareController()

        guard let pipController else {
            statusMessage = "画中画初始化失败"
            return
        }

        displayLayer.flushAndRemoveImage()

        enqueueFrame()
        startFrameTimer()

        statusMessage = "正在准备画中画"

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            guard pipController.isPictureInPicturePossible else {
                self.statusMessage = "画中画暂不可用，请稍后重试"
                self.stopTimer()
                return
            }

            pipController.startPictureInPicture()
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
        guard displayLayer.isReadyForMoreMediaData else { return }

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
              let pixelBuffer else { return }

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
              let sampleBuffer else { return }

        displayLayer.enqueue(sampleBuffer)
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
    }

    func pictureInPictureControllerDidStopPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        isActive = false
        stopTimer()
        statusMessage = "画中画已关闭"
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: Error
    ) {
        isActive = false
        stopTimer()
        statusMessage = "启动失败：" + error.localizedDescription
    }
}
