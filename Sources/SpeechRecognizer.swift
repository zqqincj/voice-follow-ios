
import Foundation
import Speech
import AVFoundation
import Combine

final class SpeechRecognizer: NSObject, ObservableObject {

    @Published var transcript = ""
    @Published var isRecording = false
    @Published var statusMessage = "等待开始"

    private let audioEngine = AVAudioEngine()
    private let speechRecognizer = SFSpeechRecognizer(
        locale: Locale(identifier: "zh-CN")
    )

    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var tapInstalled = false

    func startRecording() {
        guard !isRecording else { return }

        statusMessage = "正在申请语音识别权限"

        SFSpeechRecognizer.requestAuthorization { [weak self] authorization in
            DispatchQueue.main.async {
                guard let self = self else { return }

                guard authorization == .authorized else {
                    self.statusMessage = "请在设置中允许语音识别"
                    return
                }

                AVAudioSession.sharedInstance().requestRecordPermission {
                    granted in
                    DispatchQueue.main.async {
                        guard granted else {
                            self.statusMessage = "请允许麦克风权限"
                            return
                        }

                        self.beginRecognition()
                    }
                }
            }
        }
    }

    private func beginRecognition() {
        guard let speechRecognizer = speechRecognizer,
              speechRecognizer.isAvailable else {
            statusMessage = "语音识别暂时不可用"
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(
                .record,
                mode: .measurement,
                options: [.duckOthers]
            )
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)

            inputNode.installTap(
                onBus: 0,
                bufferSize: 1024,
                format: format
            ) { buffer, _ in
                request.append(buffer)
            }

            tapInstalled = true

            audioEngine.prepare()
            try audioEngine.start()

            isRecording = true
            statusMessage = "正在聆听"

            recognitionTask = speechRecognizer.recognitionTask(
                with: request
            ) { [weak self] result, error in

                DispatchQueue.main.async {
                    guard let self = self else { return }

                    if let result = result {
                        self.transcript =
                            result.bestTranscription.formattedString
                    }

                    if error != nil {
                        self.stopRecording()
                        self.statusMessage = "识别已结束"
                    }
                }
            }

        } catch {
            stopRecording()
            statusMessage = "启动失败：\(error.localizedDescription)"
        }
    }

    func stopRecording() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }

        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }

        recognitionRequest?.endAudio()
        recognitionRequest = nil

        recognitionTask?.cancel()
        recognitionTask = nil

        isRecording = false

        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: .notifyOthersOnDeactivation
        )

        statusMessage = "已停止"
    }
}
