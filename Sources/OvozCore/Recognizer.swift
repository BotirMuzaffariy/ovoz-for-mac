import CTinyASR
import Foundation

public struct RecognizerError: LocalizedError {
    public let message: String
    public init(message: String) { self.message = message }
    public var errorDescription: String? { message }
}

/// One loaded tinyasr model. Not thread-safe: use it from one queue at a time.
public final class Recognizer {
    public static let sampleRate = 16_000.0

    struct Word: Decodable {
        let text: String
        let join: Bool?
    }

    let models: OpaquePointer

    /// - Parameters:
    ///   - modelsDirectory: holds the uncompressed .tzf models and silero_vad.onnx.
    ///   - model: model name without extension.
    public init(modelsDirectory: URL, model: String) throws {
        let vad = modelsDirectory.appendingPathComponent("silero_vad.onnx")
        let asr = try Data(contentsOf: modelsDirectory.appendingPathComponent(model + ".tzf"), options: .mappedIfSafe)
        let vadData = try Data(contentsOf: vad)
        var err = [CChar](repeating: 0, count: 512)
        let loaded = asr.withUnsafeBytes { a in
            vadData.withUnsafeBytes { v in
                tinyasr_load(
                    a.bindMemory(to: UInt8.self).baseAddress, a.count,
                    v.bindMemory(to: UInt8.self).baseAddress, v.count,
                    &err, err.count)
            }
        }
        guard let loaded else { throw RecognizerError(message: String(cString: err)) }
        models = loaded
        tinyasr_set_threads(models, Self.performanceCores())
    }

    deinit { tinyasr_free(models) }

    /// Transcribes a finished recording.
    /// - Parameters:
    ///   - samples: mono 16 kHz audio in [-1, 1].
    ///   - language: a language of the loaded model.
    /// - Returns: the recognized text, empty when there is no speech.
    public func transcribe(_ samples: [Float], language: Language) throws -> String {
        guard !samples.isEmpty,
              let file = tinyasr_file_new(models, samples, samples.count, language.code, 0)
        else { return "" }
        defer { tinyasr_file_free(file) }

        var words: [Word] = []
        while let json = tinyasr_file_next(file) {
            words += try JSONDecoder().decode([Word].self, from: Data(String(cString: json).utf8))
        }
        return Self.text(of: words, language: language)
    }

    static func text(of words: [Word], language: Language) -> String {
        var text = ""
        for word in words {
            if !text.isEmpty, word.join != true { text += " " }
            text += word.text
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        return language.written(text)
    }

    private static func performanceCores() -> UInt32 {
        var n: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("hw.perflevel0.physicalcpu", &n, &size, nil, 0) == 0, n > 0 else { return 1 }
        return UInt32(min(n, 4))
    }
}
