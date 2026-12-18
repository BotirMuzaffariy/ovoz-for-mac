import AVFoundation
import OvozCore

/// Records the default microphone as mono 16 kHz samples, in memory only.
final class Recorder {
    private var engine: AVAudioEngine?
    private let lock = NSLock()
    private var samples: [Float] = []

    var isRunning: Bool { engine != nil }

    /// - Parameter onSamples: gets the audio as it arrives, on the audio thread. If nil, `stop` returns it all.
    func start(onSamples: (([Float]) -> Void)? = nil) throws {
        // A new engine each time follows changes of the default microphone.
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              let target = AVAudioFormat(standardFormatWithSampleRate: Recognizer.sampleRate, channels: 1),
              let converter = AVAudioConverter(from: format, to: target)
        else { throw RecognizerError(message: "Mikrofon topilmadi") }

        lock.withLock { samples = [] }
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
            let ratio = target.sampleRate / format.sampleRate
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
            guard let self, let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var consumed = false
            converter.convert(to: out, error: nil) { _, status in
                status.pointee = consumed ? .noDataNow : .haveData
                defer { consumed = true }
                return consumed ? nil : buffer
            }
            let chunk = UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength))
            if let onSamples {
                onSamples(Array(chunk))
            } else {
                self.lock.withLock { self.samples.append(contentsOf: chunk) }
            }
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        self.engine = engine
    }

    @discardableResult
    func stop() -> [Float] {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        return lock.withLock {
            defer { samples = [] }
            return samples
        }
    }
}
