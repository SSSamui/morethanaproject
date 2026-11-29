// 🎤 Talk instead of typing: what you say appears in the diary box as you
// speak (Apple's speech recognition, in your phone's language).

import AVFoundation
import Speech

@MainActor
final class Dictation: ObservableObject {
    @Published private(set) var on = false
    @Published var problem: String?

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    func toggle(current: String, update: @escaping (String) -> Void) {
        if on { stop() } else { Task { await start(current: current, update: update) } }
    }

    private func start(current: String, update: @escaping (String) -> Void) async {
        problem = nil
        let speechOK = await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0 == .authorized) }
        }
        let micOK = await AVAudioApplication.requestRecordPermission()
        guard speechOK, micOK else {
            problem = "Allow the Microphone and Speech Recognition for Puppy Pomodoro in the iPhone's Settings → Privacy & Security."
            return
        }
        guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable else {
            problem = "Voice typing isn't available right now. The 🎤 key on the keyboard works too."
            return
        }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true)
        } catch {
            problem = "The microphone is busy. Try again in a moment."
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        self.request = request
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            problem = "The microphone didn't start. Try again."
            input.removeTap(onBus: 0)
            giveAudioBack()
            return
        }

        // Keep what you already wrote; add what you say after it.
        let before = current.isEmpty || current.hasSuffix(" ") ? current : current + " "
        on = true
        task = recognizer.recognitionTask(with: request) { result, error in
            let said = result?.bestTranscription.formattedString
            let finished = error != nil || (result?.isFinal ?? false)
            Task { @MainActor in
                if let said { update(before + said) }
                if finished { self.stop() }
            }
        }
    }

    func stop() {
        guard on else { return }
        on = false
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        giveAudioBack()
    }

    /// Back to quiet playback, so Pork can keep noticing when the phone locks.
    private func giveAudioBack() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
    }
}
