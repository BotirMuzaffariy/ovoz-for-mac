/// The smallest change at the end of a text: delete some last characters, then add others.
public struct TextEdit: Equatable {
    public let deleteCount: Int
    public let insert: String

    public init(from old: String, to new: String) {
        let common = zip(old, new).prefix { $0 == $1 }.count
        deleteCount = old.count - common
        insert = String(new.dropFirst(common))
    }
}

/// Keeps live text calm: the model often changes an early word and changes it back 0.3 s later. A correction far
/// from the end waits until two updates in a row ask for it at the same place.
public struct LiveText {
    /// Corrections of this many characters or fewer are made at once.
    static let nearEnd = 12

    public private(set) var shown = ""
    private var waitingAt: Int?

    public init() {}

    /// - Returns: the edit to make now, or nil to leave the text as it is.
    public mutating func update(to text: String, isFinal: Bool = false) -> TextEdit? {
        let edit = TextEdit(from: shown, to: text)
        let place = shown.count - edit.deleteCount
        if !isFinal, edit.deleteCount > Self.nearEnd, waitingAt != place {
            waitingAt = place
            return nil
        }
        waitingAt = nil
        shown = text
        return edit
    }
}
