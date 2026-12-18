/// Decides what the dictation key does: hold to talk, or double-tap to start and press once to stop.
/// A single tap does nothing.
public struct HotkeyLogic {
    public enum Action { case none, start, stop, cancel }
    private enum State { case idle, held(since: Double), latched }

    /// A press shorter than this is a tap.
    public static let tapSeconds = 0.35
    /// The second tap must begin this soon after the first one ends.
    static let doubleTapSeconds = 0.3
    private var state = State.idle
    private var lastTap: Double?

    public init() {}

    public mutating func press(at time: Double) -> Action {
        switch state {
        case .idle:
            state = .held(since: time)
            return .start
        case .latched:
            state = .idle
            return .stop
        case .held:
            return .none
        }
    }

    public mutating func release(at time: Double) -> Action {
        guard case .held(let since) = state else { return .none }
        let isSecondTap = lastTap.map { since - $0 < Self.doubleTapSeconds } ?? false
        lastTap = nil
        guard time - since < Self.tapSeconds else {
            state = .idle
            return .stop
        }
        if isSecondTap {
            state = .latched
            return .none
        }
        state = .idle
        lastTap = time
        return .cancel
    }

    /// Another key or a click: while the key is held it is an ordinary shortcut, not dictation.
    public mutating func otherInput(isEscape: Bool) -> Action {
        lastTap = nil
        switch state {
        case .held:
            break
        case .latched where isEscape:
            break
        default:
            return .none
        }
        state = .idle
        return .cancel
    }

    public mutating func reset() {
        state = .idle
        lastTap = nil
    }
}
