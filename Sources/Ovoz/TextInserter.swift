import AppKit

/// Types text at the cursor of the active app: pastes it, then puts the old clipboard back.
enum TextInserter {
    /// Leaves the text on the clipboard for the user to paste.
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    static func insert(_ text: String) {
        let board = NSPasteboard.general
        let saved = (board.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }

        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        // Clipboard managers skip items with this type.
        item.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        board.clearContents()
        board.writeObjects([item])
        let ours = board.changeCount

        Keyboard.paste()

        // The target app reads the clipboard asynchronously.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            guard board.changeCount == ours else { return }
            board.clearContents()
            board.writeObjects(saved)
        }
    }
}
