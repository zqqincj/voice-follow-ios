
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
    private var isStopping = false
    private var startGenerationID = 0

    func startRecording() {
        guard !isRecording else { return }

        startGenerationID += 1
        let currentGeneration = startGenerationID

        statusMessage = "正在申请权限"

        SFSpeechRecognizer.requestAuthorization { [weak self] authorization in
            DispatchQueue.main.async {
                guard let self else { return }
                guard self.startGenerationID == currentGeneration else { return }

                guard authorization == .authorized else {
                    self.statusMessage = "语音识别权限未开启"
                    return
                }

                AVAudioSession.sharedInstance().requestRecordPermission {
                    [weak self] granted in

                    DispatchQueue.main.async {
                        guard let self else { return }
                        guard self.startGenerationID == currentGeneration else { return }

                        guard granted else {
                            self.statusMessage = "麦克风权限未开启"
                            return
                        }

                        self.beginRecognition(generation: currentGeneration)
                    }
                }
            }
        }
    }

    private func beginRecognition(generation: Int) {
        guard startGenerationID == generation else { return }
        guard !isRecording else { return }

        isStopping = false

        guard let speechRecognizer,
              speechRecognizer.isAvailable else {
            statusMessage = "语音识别服务暂时不可用"
            return
        }

        stopAudioResources()

        do {
            let session = AVAudioSession.sharedInstance()

            try session.setCategory(
                .record,
                mode: .measurement,
                options: [.duckOthers]
            )

            try session.setActive(true)

            guard startGenerationID == generation else {
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
                return
            }

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.taskHint = .dictation

            recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)

            guard format.sampleRate > 0,
                  format.channelCount > 0 else {
                throw NSError(
                    domain: "VoiceFollow",
                    code: 1001,
                    userInfo: [
                        NSLocalizedDescriptionKey: "无法获取麦克风音频格式"
                    ]
                )
            }

            inputNode.installTap(
                onBus: 0,
                bufferSize: 2048,
                format: format
            ) { buffer, _ in
                request.append(buffer)
            }

            tapInstalled = true

            // 先建立识别任务，再启动录音引擎
            recognitionTask = speechRecognizer.recognitionTask(
                with: request
            ) { [weak self] result, error in

                DispatchQueue.main.async {
                    guard let self else { return }
                    guard self.startGenerationID == generation else { return }

                    if let result {
                        self.transcript =
                            result.bestTranscription.formattedString

                        self.statusMessage = result.isFinal
                            ? "本段识别完成"
                            : "正在聆听"
                    }

                    if let error, !self.isStopping {
                        self.finishWithError(error)
                    }
                }
            }

            audioEngine.prepare()
            try audioEngine.start()

            guard startGenerationID == generation else {
                stopAudioResources()
                return
            }

            isRecording = true
            statusMessage = "正在聆听"

        } catch {
            stopAudioResources()
            isRecording = false
            statusMessage = "启动失败：" + error.localizedDescription
        }
    }

    func stopRecording() {
        startGenerationID += 1
        guard !isStopping else { return }

        isStopping = true
        stopAudioResources()

        isRecording = false
        statusMessage = "已停止"
    }

    private func finishWithError(_ error: Error) {
        stopAudioResources()
        isRecording = false
        statusMessage = "识别出错：" + error.localizedDescription
    }

    private func stopAudioResources() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }

        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }

        audioEngine.reset()

        recognitionRequest?.endAudio()
        recognitionRequest = nil

        recognitionTask?.cancel()
        recognitionTask = nil

        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: .notifyOthersOnDeactivation
        )
    }
}
