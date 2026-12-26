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
