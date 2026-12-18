import OvozCore

/// The text one live dictation has typed at the cursor. Corrections press Backspace, so it must be
/// stopped as soon as the cursor may have moved.
final class LiveTyping {
    private var text = LiveText()
    private(set) var isActive = true

    func update(to newText: String, isFinal: Bool = false) {
        guard isActive, let edit = text.update(to: newText, isFinal: isFinal) else { return }
        Keyboard.deleteBackward(edit.deleteCount)
        Keyboard.type(edit.insert)
    }

    func stop() { isActive = false }
}
