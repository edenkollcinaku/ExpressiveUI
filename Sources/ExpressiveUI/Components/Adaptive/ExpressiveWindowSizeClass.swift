import SwiftUI

/// How much room the app's window has, in the few steps that a layout is planned for. Compose's
/// `WindowSizeClass`.
///
/// ```swift
/// @Environment(\.expressiveWindowSizeClass) private var window
///
/// if window.width >= .expanded { Preview() }
/// ```
///
/// It is the window that counts and not the device. An app in a third of an iPad has the room of a
/// phone, and the class changes while the window is being resized.
public struct ExpressiveWindowSizeClass: Equatable, Sendable {
    /// Compose's `WindowWidthSizeClass`. Each begins at its own width and ends short of the next.
    public enum Width: Int, CaseIterable, Comparable, Sendable {
        /// Under 600pt: a phone held upright.
        case compact
        /// From 600pt: a small tablet held upright.
        case medium
        /// From 840pt: a tablet, or a large phone on its side.
        case expanded
        /// From 1200pt: a large tablet on its side, a window on a Mac.
        case large
        /// From 1600pt: most of a desktop display.
        case extraLarge

        public init(_ width: CGFloat) {
            self = Self.allCases.last { width >= $0.lowerBound } ?? .compact
        }

        /// The narrowest window that is in this class.
        public var lowerBound: CGFloat {
            switch self {
            case .compact: return 0
            case .medium: return 600
            case .expanded: return 840
            case .large: return 1200
            case .extraLarge: return 1600
            }
        }

        public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// Compose's `WindowHeightSizeClass`.
    public enum Height: Int, CaseIterable, Comparable, Sendable {
        /// Under 480pt: a phone on its side.
        case compact
        /// From 480pt: most phones held upright, most tablets on their side.
        case medium
        /// From 900pt: a large phone or a tablet held upright.
        case expanded

        public init(_ height: CGFloat) {
            self = Self.allCases.last { height >= $0.lowerBound } ?? .compact
        }

        /// The lowest window that is in this class.
        public var lowerBound: CGFloat {
            switch self {
            case .compact: return 0
            case .medium: return 480
            case .expanded: return 900
            }
        }

        public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    public var width: Width
    public var height: Height

    public init(width: Width, height: Height) {
        self.width = width
        self.height = height
    }

    /// The class of a window of this size, safe area included.
    public init(_ size: CGSize) {
        self.init(width: Width(size.width), height: Height(size.height))
    }

    /// The class of a window that `proxy` has all of.
    init(_ proxy: GeometryProxy) {
        let insets = proxy.safeAreaInsets
        self.init(
            CGSize(
                width: proxy.size.width + insets.leading + insets.trailing,
                height: proxy.size.height + insets.top + insets.bottom
            )
        )
    }
}

private struct ExpressiveMeasuredWindowKey: EnvironmentKey {
    static let defaultValue: ExpressiveWindowSizeClass? = nil
}

extension EnvironmentValues {
    /// Nil until something has measured the window.
    var expressiveMeasuredWindow: ExpressiveWindowSizeClass? {
        get { self[ExpressiveMeasuredWindowKey.self] }
        set { self[ExpressiveMeasuredWindowKey.self] = newValue }
    }
}

public extension EnvironmentValues {
    /// The class of the window this view is in: inside one of the adaptive scaffolds, or below
    /// `expressiveWindowSizeClass()`. Anywhere else it is a phone held upright, compact by medium.
    var expressiveWindowSizeClass: ExpressiveWindowSizeClass {
        get { expressiveMeasuredWindow ?? ExpressiveWindowSizeClass(width: .compact, height: .medium) }
        set { expressiveMeasuredWindow = newValue }
    }
}

public extension View {
    /// Tells everything in this view how large the app's window is, as
    /// `@Environment(\.expressiveWindowSizeClass)`.
    ///
    /// Put it around the whole window, once. It takes all the room there is and measures that, and
    /// inside another one it leaves the class as it is, so a scaffold beside a navigation rail still
    /// goes by the window and not by what the rail has left. Crossing from one class into another
    /// changes a value in the environment and nothing else, so the page keeps its state.
    func expressiveWindowSizeClass() -> some View {
        modifier(ExpressiveWindowReader())
    }
}

private struct ExpressiveWindowReader: ViewModifier {
    @Environment(\.expressiveMeasuredWindow) private var measured

    func body(content: Content) -> some View {
        GeometryReader { proxy in
            content
                .environment(\.expressiveMeasuredWindow, measured ?? ExpressiveWindowSizeClass(proxy))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
