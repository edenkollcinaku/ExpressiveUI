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

extension ExpressiveMotionScheme {
    /// Springs that take seconds, for looking at something on its way.
    static let slow: ExpressiveMotionScheme = {
        let spring = ExpressiveSpring(dampingRatio: 1, stiffness: 4)
        return ExpressiveMotionScheme(
            defaultSpatial: spring, fastSpatial: spring, slowSpatial: spring,
            defaultEffects: spring, fastEffects: spring, slowEffects: spring
        )
    }()
}

/// What is drawn in the middle of `frame`, which is in the coordinates of the window.
@MainActor
func colour(at frame: CGRect, in window: NSWindow) throws -> NSColor {
    let view = try XCTUnwrap(window.contentView)
    let picture = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
    view.cacheDisplay(in: view.bounds, to: picture)
    let scale = CGFloat(picture.pixelsWide) / view.bounds.width
    return try XCTUnwrap(picture.colorAt(x: Int(frame.midX * scale), y: Int(frame.midY * scale))?.usingColorSpace(.sRGB))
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

/// Presses the button of that name in `content` as VoiceOver does, through its accessibility element.
/// False when there is no such button or it cannot be pressed.
@MainActor
func pressWithVoiceOver<Content: View>(
    _ name: String, in content: Content, settling seconds: TimeInterval = 0.05
) -> Bool {
    withVoiceOver(in: content) { buttons in
        guard let button = buttons().first(where: { $0.name == name })?.element else { return false }
        let press = NSSelectorFromString("accessibilityPerformPress")
        typealias Press = @convention(c) (NSObject, Selector) -> Bool
        let isPressed = unsafeBitCast(button.method(for: press), to: Press.self)(button, press)
        settle(seconds)
        return isPressed
    }
}

/// Whether VoiceOver takes the button of that name in `content` for a tab. Nil when there is none.
@MainActor
func readsAsTab<Content: View>(_ name: String, in content: Content) -> Bool? {
    withVoiceOver(in: content) { buttons in buttons().first { $0.name == name }?.isInTabBar }
}

/// The names of the buttons VoiceOver finds in `content`, in its order.
@MainActor
func buttonsForVoiceOver<Content: View>(in content: Content) -> [String] {
    withVoiceOver(in: content) { $0().map(\.name) }
}

/// The names of the buttons VoiceOver finds once `action`, one of those that `button` offers beside being
/// pressed, has been chosen. Nil if there is no such action.
@MainActor
func buttonsForVoiceOver<Content: View>(
    in content: Content, after action: String, of button: String
) -> [String]? {
    withVoiceOver(in: content) { buttons in
        let element = buttons().first { $0.name == button }?.element
        let actions = element?.perform(NSSelectorFromString("accessibilityCustomActions"))?.takeUnretainedValue()
        guard let action = (actions as? [NSAccessibilityCustomAction])?.first(where: { $0.name == action }) else {
            return nil
        }
        _ = action.handler?()
        settle(0.8)
        return buttons().map(\.name)
    }
}

/// The size of the frame that VoiceOver draws round the button of that name.
@MainActor
func sizeForVoiceOver<Content: View>(of name: String, in content: Content) -> CGSize? {
    withVoiceOver(in: content) { buttons in
        let frame = NSSelectorFromString("accessibilityFrame")
        typealias Frame = @convention(c) (NSObject, Selector) -> CGRect
        return buttons().first { $0.name == name }.map {
            unsafeBitCast($0.element.method(for: frame), to: Frame.self)($0.element, frame).size
        }
    }
}

private typealias VoiceOverButton = (name: String, element: NSObject, isInTabBar: Bool)

/// SwiftUI's elements only answer to the selectors of `NSAccessibilityProtocol`, and only exist once
/// something says that an assistive technology is looking.
@MainActor
private func withVoiceOver<Content: View, Result>(
    in content: Content, _ body: (_ buttons: () -> [VoiceOverButton]) -> Result
) -> Result {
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
    func buttons(in element: NSObject, _ isInTabBar: Bool) -> [VoiceOverButton] {
        let role = read("accessibilityRole", of: element) as? String
        if role == NSAccessibility.Role.button.rawValue {
            return [(read("accessibilityLabel", of: element) as? String ?? "", element, isInTabBar)]
        }
        let isInTabBar = isInTabBar || role == NSAccessibility.Role.tabGroup.rawValue
        return (read("accessibilityChildren", of: element) as? [NSObject] ?? []).flatMap { buttons(in: $0, isInTabBar) }
    }
    return body { window.contentView.map { buttons(in: $0, false) } ?? [] }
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
