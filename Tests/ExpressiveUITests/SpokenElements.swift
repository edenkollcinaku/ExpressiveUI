#if os(macOS)
import AppKit
import SwiftUI

/// What VoiceOver finds of one element.
struct SpokenElement {
    let role: NSAccessibility.Role
    let label: String?
    let isEnabled: Bool
    let isSelected: Bool
    let size: CGSize
}

/// Every named or pressable element of `content`, in the order VoiceOver goes through them.
@MainActor
func spokenElements<Content: View>(in content: Content) -> [SpokenElement] {
    NSApplication.shared.perform(
        NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface"
    )
    let window = offscreenWindow(content, size: CGSize(width: 402, height: 874))
    defer { window.close() }
    settle(0.2)

    func read(_ selector: String, of element: NSObject) -> Any? {
        let selector = NSSelectorFromString(selector)
        return element.responds(to: selector) ? element.perform(selector)?.takeUnretainedValue() : nil
    }
    func flag(_ selector: String, of element: NSObject) -> Bool {
        let selector = NSSelectorFromString(selector)
        guard element.responds(to: selector) else { return false }
        typealias Read = @convention(c) (NSObject, Selector) -> Bool
        return unsafeBitCast(element.method(for: selector), to: Read.self)(element, selector)
    }
    func size(of element: NSObject) -> CGSize {
        let selector = NSSelectorFromString("accessibilityFrame")
        guard element.responds(to: selector) else { return .zero }
        typealias Read = @convention(c) (NSObject, Selector) -> CGRect
        return unsafeBitCast(element.method(for: selector), to: Read.self)(element, selector).size
    }
    func collect(_ element: NSObject) -> [SpokenElement] {
        let children = read("accessibilityChildren", of: element) as? [NSObject] ?? []
        let role = NSAccessibility.Role(rawValue: read("accessibilityRole", of: element) as? String ?? "")
        let label = read("accessibilityLabel", of: element) as? String
        let own = SpokenElement(
            role: role, label: label, isEnabled: flag("isAccessibilityEnabled", of: element),
            isSelected: flag("isAccessibilitySelected", of: element), size: size(of: element)
        )
        let isWorthwhile = label?.isEmpty == false || role == .button || role == .checkBox
        return (isWorthwhile ? [own] : []) + children.flatMap(collect)
    }
    return window.contentView.map(collect) ?? []
}
#endif
