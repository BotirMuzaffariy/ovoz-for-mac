import AppKit

/// Posts key events to the active app.
enum Keyboard {
    private static let vKey: CGKeyCode = 9
    private static let backspace: CGKeyCode = 51
    /// Marks our own events, so the hotkey monitor can tell them from the user's.
    private static let marker: Int64 = 0x4F564F5A
    /// The most UTF-16 units one key event carries.
    private static let maxUnits = 20

    static func isOurs(_ event: NSEvent) -> Bool {
        event.cgEvent?.getIntegerValueField(.eventSourceUserData) == marker
    }

    static func paste() { press(vKey, flags: .maskCommand) }

    static func deleteBackward(_ count: Int) {
        for _ in 0..<count { press(backspace) }
    }

    static func type(_ text: String) {
        var chunk: [UInt16] = []
        for character in text {
            let units = Array(String(character).utf16)
            if chunk.count + units.count > maxUnits {
                press(0, text: chunk)
                chunk = []
            }
            chunk += units
        }
        if !chunk.isEmpty { press(0, text: chunk) }
    }

    /// Flags are always set: the user may be holding Option, and Option-Backspace deletes a word.
    private static func press(_ key: CGKeyCode, flags: CGEventFlags = [], text: [UInt16]? = nil) {
        let source = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { continue }
            if let text { event.keyboardSetUnicodeString(stringLength: text.count, unicodeString: text) }
            event.flags = flags
            event.setIntegerValueField(.eventSourceUserData, value: marker)
            event.post(tap: .cghidEventTap)
        }
    }
}
