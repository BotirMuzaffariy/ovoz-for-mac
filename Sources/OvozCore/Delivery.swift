/// What has the keyboard focus, as far as the active app tells.
public enum Focus<Element: Equatable>: Equatable {
    /// A place to type.
    case text(Element)
    /// Something that is certainly not a place to type: keys sent to it would act as shortcuts.
    case notText
    /// The app does not say, or what it says can be either.
    case unknown
    /// The app did not answer in time.
    case noAnswer
}

public enum FocusRole {
    private static let text: Set = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]
    private static let notText: Set = [
        "AXButton", "AXCheckBox", "AXRadioButton", "AXRadioGroup", "AXPopUpButton", "AXMenuButton", "AXMenu",
        "AXMenuItem", "AXMenuBar", "AXMenuBarItem", "AXSlider", "AXImage", "AXLink", "AXList", "AXOutline", "AXRow",
        "AXBrowser", "AXScrollArea", "AXScrollBar", "AXTabGroup", "AXToolbar", "AXStaticText", "AXDisclosureTriangle",
    ]

    /// Web areas, tables and groups stay unknown: some are editors (mail messages, spreadsheets), some are not.
    public static func isText(_ role: String) -> Bool? {
        if text.contains(role) { return true }
        return notText.contains(role) ? false : nil
    }
}

/// Decides where the text of one live dictation goes, so that no key reaches anything but the text field it began in.
public struct LiveDelivery<Element: Equatable> {
    public enum Step: Equatable { case type(TextEdit), preview, nothing }
    public enum End: Equatable { case type(TextEdit), paste, copy, nothing }
    private enum State {
        case typing(Element)
        /// No text field at the start: decide at the end.
        case deferred
        /// The focus left the field with a part of the text in it: only the clipboard is safe.
        case detached
        case stopped
    }

    private var state: State
    private var text = LiveText()

    public init(focus: Focus<Element>) {
        if case .text(let element) = focus { state = .typing(element) } else { state = .deferred }
    }

    public var isTyping: Bool {
        if case .typing = state { return true }
        return false
    }

    public mutating func update(to newText: String, focus: @autoclosure () -> Focus<Element>) -> Step {
        switch state {
        case .typing(let element):
            let now = focus()
            if now == .noAnswer { return .nothing } // the next update brings the same text
            guard now == .text(element) else {
                state = .detached
                return .preview
            }
            return text.update(to: newText).map { .type($0) } ?? .nothing
        case .deferred, .detached:
            return .preview
        case .stopped:
            return .nothing
        }
    }

    public mutating func finish(with finalText: String, focus: @autoclosure () -> Focus<Element>) -> End {
        defer { state = .stopped }
        switch state {
        case .typing(let element):
            guard focus() == .text(element) else { return finalText.isEmpty ? .nothing : .copy }
            let edit = text.update(to: finalText.isEmpty ? "" : finalText + " ", isFinal: true)
            return edit.map { .type($0) } ?? .nothing
        case .deferred:
            if finalText.isEmpty { return .nothing }
            return focus() == .notText ? .copy : .paste
        case .detached:
            return finalText.isEmpty ? .nothing : .copy
        case .stopped:
            return .nothing
        }
    }

    /// Another app came to the front.
    public mutating func detach() {
        if isTyping { state = .detached }
    }

    /// The user typed or clicked: the rest is dropped.
    public mutating func stop() { state = .stopped }
}
