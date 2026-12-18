import CTinyASR
import Foundation

/// Recognizes speech while it is being spoken. Use it on the same queue as its recognizer.
public final class LiveSession {
    private struct Event: Decodable {
        let type: String
        let words: [Recognizer.Word]?
        let open: [Recognizer.Word]?
        let tail: [Recognizer.Word]?
    }

    private let recognizer: Recognizer // owns the models the session reads
    private let language: Language
    private var session: OpaquePointer?
    private var committed: [Recognizer.Word] = []
    private var open: [Recognizer.Word] = []

    public init(recognizer: Recognizer, language: Language) {
        self.recognizer = recognizer
        self.language = language
        session = tinyasr_session_new(recognizer.models, language.code, nil, nil, 0, 0)
    }

    deinit { tinyasr_session_free(session) }

    /// Feeds mono 16 kHz audio.
    /// - Returns: the whole text so far if it may have changed. Its last words can still change.
    public func push(_ samples: [Float]) throws -> String? {
        guard let session, !samples.isEmpty else { return nil }
        guard try apply(tinyasr_session_push(session, samples, samples.count)) else { return nil }
        // The model ends every unfinished text with a full stop.
        return open.isEmpty ? text() : withoutTrailingDots(text())
    }

    /// Ends the audio.
    /// - Returns: the final text.
    public func finish() throws -> String {
        guard let session else { return text() }
        _ = try apply(tinyasr_session_finish(session))
        tinyasr_session_free(session)
        self.session = nil
        let result = text()
        // "..." marks speech cut off in mid-sentence, which is normal for dictation.
        return result.hasSuffix("...") ? withoutTrailingDots(result) : result
    }

    private func apply(_ json: UnsafePointer<CChar>?) throws -> Bool {
        guard let json else { return false }
        let events = try JSONDecoder().decode([Event].self, from: Data(String(cString: json).utf8))
        var changed = false
        for event in events {
            switch event.type {
            case "commit":
                committed += event.words ?? []
                open = []
                changed = true
            case "partial":
                open = (event.open ?? []) + (event.tail ?? [])
                changed = true
            default:
                break
            }
        }
        return changed
    }

    private func text() -> String {
        Recognizer.text(of: committed + open, language: language)
    }

    private func withoutTrailingDots(_ text: String) -> String {
        var text = text
        while text.last == "." || text.last == "…" { text.removeLast() }
        return text
    }
}
