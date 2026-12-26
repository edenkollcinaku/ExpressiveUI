import SwiftUI

/// Tells a tap that is to open the menu from the one that has just closed it.
///
/// A touch on the field while the menu is open is a touch outside the menu, and shuts it as it lands. By
/// the time it lifts the menu is shut, and to a tap it would look like something to open. In Compose the
/// gesture starts over when the menu closes, and never sees the finger lift.
final class ExpressiveDropdownPress {
    /// Whether the menu was open when the last touch on the field landed.
    fileprivate(set) var hasClosedTheMenu = false

    #if canImport(UIKit)
    fileprivate weak var view: UIView?

    /// Puts the keyboard away, for a field that has none. The focus does it too by moving here, but before
    /// iOS 17 it does not move to what cannot be typed in, and the field that was typed in would stay lit
    /// with this one.
    func endTyping() { view?.window?.endEditing(true) }
    #endif
}

/// Sees a touch land on the field without taking part in it, in the way of ``ExpressiveTouchProbe``. The
/// window over the page has heard of the touch by then, but closes the menu only after it has been dealt
/// with.
///
/// It also takes the Escape key while the menu is open, ahead of a Cancel button in the same dialog. The menu
/// is in front, so it is the one to close.
#if canImport(UIKit)
struct ExpressiveDropdownProbe: UIViewRepresentable {
    let press: ExpressiveDropdownPress
    let isExpanded: Bool
    let onEscape: () -> Void

    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ view: Probe, context: Context) {
        view.press = press
        view.onEscape = onEscape
        view.isExpanded = isExpanded
        press.view = view
    }

    static func dismantleUIView(_ view: Probe, coordinator: ()) { view.isExpanded = false }

    final class Probe: UIView, ExpressiveEscapable {
        var press: ExpressiveDropdownPress?
        var onEscape: () -> Void = {}
        var isExpanded = false {
            didSet { if isExpanded != oldValue { isExpanded ? listen() : stop() } }
        }
        private weak var host: ExpressiveLayerHost?

        /// Only in a layer, whose own shortcuts would come first. In a page the field hears the key itself.
        private func listen() {
            host = sequence(first: self as UIResponder, next: \.next).lazy.compactMap { $0 as? ExpressiveLayerHost }.first
            host?.escapable = self
        }

        private func stop() {
            if host?.escapable === self { host?.escapable = nil }
        }

        func escape() { onEscape() }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if isExpanded, window != nil { listen() }
        }

        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            if bounds.contains(point), event?.type == .touches { press?.hasClosedTheMenu = isExpanded }
            return nil
        }
    }
}
#else
struct ExpressiveDropdownProbe: NSViewRepresentable {
    let press: ExpressiveDropdownPress
    let isExpanded: Bool
    let onEscape: () -> Void

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) {
        view.press = press
        view.onEscape = onEscape
        view.isExpanded = isExpanded
    }

    static func dismantleNSView(_ view: Probe, coordinator: ()) { view.isExpanded = false }

    final class Probe: NSView {
        var press: ExpressiveDropdownPress?
        var onEscape: () -> Void = {}
        var isExpanded = false {
            didSet { if isExpanded != oldValue { isExpanded ? listen() : stop() } }
        }
        private var monitor: Any?

        private func listen() {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                let isEscape = event.charactersIgnoringModifiers == "\u{1B}"
                let isTaken = MainActor.assumeIsolated {
                    guard let self, isEscape, event.window === self.window else { return false }
                    self.onEscape()
                    return true
                }
                return isTaken ? nil : event
            }
        }

        private func stop() {
            monitor.map(NSEvent.removeMonitor)
            monitor = nil
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            if frame.contains(point), NSApp.currentEvent?.type == .leftMouseDown { press?.hasClosedTheMenu = isExpanded }
            return nil
        }
    }
}
#endif
