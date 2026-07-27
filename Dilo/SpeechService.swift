@preconcurrency import AVFoundation

@MainActor
final class SpeechService: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, slowly: Bool) {
        stop()
        guard prepareAudioSession() else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredSpanishVoice()
        utterance.rate = slowly ? 0.18 : 0.44
        utterance.pitchMultiplier = 1.0
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        } else {
            releaseAudioSession()
        }
    }

    private func preferredSpanishVoice() -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice(language: "es-ES")
            ?? AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix("es") }
    }

    private func prepareAudioSession() -> Bool {
        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try audioSession.setActive(true)
            return true
        } catch {
            debugPrint("TTS audio session error:", error)
            return false
        }
    }

    private func releaseAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        } catch {
            debugPrint("TTS audio session release error:", error)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.releaseAudioSession() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.releaseAudioSession() }
    }
}
