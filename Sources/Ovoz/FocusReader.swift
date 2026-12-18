import ApplicationServices
import OvozCore

/// Asks the active app, through Accessibility, what has the keyboard focus.
enum FocusReader {
    struct Element: Equatable {
        let ref: AXUIElement
        static func == (a: Element, b: Element) -> Bool { CFEqual(a.ref, b.ref) }
    }

    /// Runs on the main thread, so a hung app must not hold it for long.
    private static let timeout: Float = 0.3

    static func current() -> Focus<Element> {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, timeout)
        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &value) {
        case .success: break
        case .cannotComplete: return .noAnswer
        default: return .unknown
        }
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return .unknown }
        let element = value as! AXUIElement
        AXUIElementSetMessagingTimeout(element, timeout)

        var role: CFTypeRef?
        switch AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) {
        case .success: break
        case .cannotComplete: return .noAnswer
        default: return .unknown
        }
        switch (role as? String).flatMap(FocusRole.isText) {
        case true?: return .text(Element(ref: element))
        case false?: return .notText
        case nil: return .unknown
        }
    }
}
