import OvozCore

/// Carries out the delivery of one live dictation.
final class LiveTyping {
    private var delivery = LiveDelivery(focus: FocusReader.current())

    var isTyping: Bool { delivery.isTyping }

    /// - Returns: true if the text was not typed and should be shown on the screen.
    func update(to text: String) -> Bool {
        switch delivery.update(to: text, focus: FocusReader.current()) {
        case .type(let edit): type(edit)
        case .preview: return true
        case .nothing: break
        }
        return false
    }

    /// - Returns: true if the text went to the clipboard only.
    func finish(with text: String) -> Bool {
        switch delivery.finish(with: text, focus: FocusReader.current()) {
        case .type(let edit): type(edit)
        case .paste: TextInserter.insert(text + " ")
        case .copy:
            TextInserter.copy(text)
            return true
        case .nothing: break
        }
        return false
    }

    func detach() { delivery.detach() }
    func stop() { delivery.stop() }

    private func type(_ edit: TextEdit) {
        Keyboard.deleteBackward(edit.deleteCount)
        Keyboard.type(edit.insert)
    }
}
