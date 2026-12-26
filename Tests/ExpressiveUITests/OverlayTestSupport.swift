#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Frames that a laid out view reported, by name.
@MainActor
final class FrameLog {
    fileprivate(set) var frames: [String: CGRect] = [:]

    subscript(name: String) -> CGRect { frames[name] ?? .null }
}

extension View {
    /// Writes this view's frame down under `name`, in the coordinates of the window.
    func logFrame(_ name: String, to log: FrameLog) -> some View {
        background(
            GeometryReader { proxy -> Color in
                let frame = proxy.frame(in: .global)
                MainActor.assumeIsolated { log.frames[name] = frame }
                return Color.clear
            }
        )
    }
}

/// A real window, off the screen.
@MainActor
func offscreenWindow<Content: View>(_ content: Content, size: CGSize) -> NSWindow {
    let window = NSWindow(
        contentRect: CGRect(origin: CGPoint(x: -4000, y: -4000), size: size),
        styleMask: [.borderless], backing: .buffered, defer: false
    )
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: content.frame(maxWidth: .infinity, maxHeight: .infinity))
    window.orderFrontRegardless()
    settle(0.05)
    return window
}

@MainActor
func settle(_ seconds: TimeInterval) {
    RunLoop.main.run(until: Date().addingTimeInterval(seconds))
}

/// Offers a key to `window` as the application would if it were the key window.
@MainActor
func pressKey(_ key: String, in window: NSWindow) -> Bool {
    NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
        context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 0
    ).map(window.performKeyEquivalent) ?? false
}

/// A button as VoiceOver finds it in `content`. SwiftUI's elements only answer to the selectors of
/// `NSAccessibilityProtocol`, and only exist once something says that an assistive technology is looking.
@MainActor
private func withVoiceOver<Content: View, Result>(
    on name: String, in content: Content, _ body: (_ button: NSObject, _ isInTabBar: Bool) -> Result
) -> Result? {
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
    func find(in element: NSObject, _ isInTabBar: Bool) -> (NSObject, Bool)? {
        let role = read("accessibilityRole", of: element) as? String
        if role == NSAccessibility.Role.button.rawValue, read("accessibilityLabel", of: element) as? String == name {
            return (element, isInTabBar)
        }
        let children = read("accessibilityChildren", of: element) as? [NSObject] ?? []
        let isInTabBar = isInTabBar || role == NSAccessibility.Role.tabGroup.rawValue
        return children.lazy.compactMap { find(in: $0, isInTabBar) }.first
    }
    return window.contentView.flatMap { find(in: $0, false) }.map(body)
}

/// Presses the button of that name in `content` as VoiceOver does, through its accessibility element.
/// False when there is no such button or it cannot be pressed.
@MainActor
func pressWithVoiceOver<Content: View>(_ name: String, in content: Content) -> Bool {
    withVoiceOver(on: name, in: content) { button, _ in
        let press = NSSelectorFromString("accessibilityPerformPress")
        typealias Press = @convention(c) (NSObject, Selector) -> Bool
        let isPressed = unsafeBitCast(button.method(for: press), to: Press.self)(button, press)
        settle(0.05)
        return isPressed
    } ?? false
}

/// Whether VoiceOver takes the button of that name in `content` for a tab. Nil when there is none.
@MainActor
func readsAsTab<Content: View>(_ name: String, in content: Content) -> Bool? {
    withVoiceOver(on: name, in: content) { $1 }
}

/// The labels and values a screen reader finds in `window`, in its order.
@MainActor
func accessibleWords(in window: NSWindow) -> [String] {
    // SwiftUI only makes the elements once something says that an assistive technology is looking.
    NSApplication.shared.perform(
        NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface"
    )
    settle(0.2)
    func read(_ selector: String, of element: NSObject) -> Any? {
        let selector = NSSelectorFromString(selector)
        return element.responds(to: selector) ? element.perform(selector)?.takeUnretainedValue() : nil
    }
    func words(of element: NSObject) -> [String] {
        let own = ["accessibilityLabel", "accessibilityValue"].compactMap { read($0, of: element) as? String }
        let children = read("accessibilityChildren", of: element) as? [NSObject] ?? []
        return own.filter { !$0.isEmpty } + children.flatMap(words)
    }
    return window.contentView.map(words) ?? []
}

/// Lays `content` out in a space of `size` and gives back the frames it logged.
@MainActor
func layOut<Content: View>(
    in size: CGSize, direction: LayoutDirection = .leftToRight, @ViewBuilder _ content: (FrameLog) -> Content
) -> FrameLog {
    let log = FrameLog()
    let window = offscreenWindow(content(log).environment(\.layoutDirection, direction), size: size)
    window.close()
    return log
}
#endif
