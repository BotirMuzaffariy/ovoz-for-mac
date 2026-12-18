import AVFoundation

/// Reads any audio file macOS can decode as mono 16 kHz samples.
public func readSamples(_ url: URL) throws -> [Float] {
    let file = try AVAudioFile(forReading: url)
    guard file.length > 0 else { return [] }
    guard
        let target = AVAudioFormat(standardFormatWithSampleRate: Recognizer.sampleRate, channels: 1),
        let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
        let converter = AVAudioConverter(from: file.processingFormat, to: target)
    else { throw RecognizerError(message: "Unsupported audio format") }
    try file.read(into: input)

    let ratio = target.sampleRate / file.processingFormat.sampleRate
    let capacity = AVAudioFrameCount(Double(input.frameLength) * ratio) + 4096
    guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else {
        throw RecognizerError(message: "Out of memory")
    }
    var consumed = false
    var error: NSError?
    converter.convert(to: output, error: &error) { _, status in
        if consumed {
            status.pointee = .endOfStream
            return nil
        }
        consumed = true
        status.pointee = .haveData
        return input
    }
    if let error { throw error }
    return Array(UnsafeBufferPointer(start: output.floatChannelData![0], count: Int(output.frameLength)))
}
