import SwiftUI

/// What sends a dialog away besides its own buttons. Compose's `DialogProperties`.
public struct ExpressiveDialogDismissal: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) { self.rawValue = rawValue }

    /// A tap on the scrim. `dismissOnClickOutside`.
    public static let outsideTap = ExpressiveDialogDismissal(rawValue: 1 << 0)
    /// The Escape key, and VoiceOver's two-finger scrub: what the back gesture is on Android.
    /// `dismissOnBackPress`.
    public static let escape = ExpressiveDialogDismissal(rawValue: 1 << 1)

    /// Both, which is the default.
    public static let all: ExpressiveDialogDismissal = [.outsideTap, .escape]
}

/// The colours of a dialog. Whatever is left nil comes from the theme.
public struct ExpressiveDialogColors: Equatable, Sendable {
    /// `surfaceContainerHigh`, or `surface` for a full-screen dialog.
    public var container: Color?
    /// `secondary`, or `onSurface` for the close button of a full-screen dialog.
    public var icon: Color?
    /// `onSurface`.
    public var title: Color?
    /// `onSurfaceVariant`, or `onSurface` for the content of a full-screen dialog.
    public var content: Color?

    public init(container: Color? = nil, icon: Color? = nil, title: Color? = nil, content: Color? = nil) {
        self.container = container
        self.icon = icon
        self.title = title
        self.content = content
    }
}

public extension View {
    /// Shows a dialog with whatever you put in it: a list to choose from, a slider, a form of one or
    /// two fields. Compose's `BasicAlertDialog`.
    ///
    /// ```swift
    /// .expressiveDialog(isPresented: $isPickingRingtone) {
    ///     RingtonePicker(selection: $ringtone)
    ///         .padding(24)
    /// }
    /// ```
    ///
    /// The container is Material's: its colour, its corner, and a width between 280 and 560 that the
    /// content decides. Padding is yours, since a list wants less of it than a paragraph does. For a
    /// title, a message and a button or two use `expressiveAlert`.
    ///
    /// - Parameters:
    ///   - isPresented: Set false to take the dialog away. A tap outside and the Escape key set it
    ///     too, unless `dismissal` says otherwise.
    ///   - usesPlatformWidth: Keeps the dialog to the width Android gives its own, which is 320 on a
    ///     phone. False lets it be as wide as the window, up to 560.
    ///     `DialogProperties.usePlatformDefaultWidth`.
    ///   - dismissal: What sends the dialog away besides your own buttons.
    ///   - colors: Only `container` and `content` have anything to paint here. A clear container
    ///     leaves the surface to you.
    ///   - shape: Nil for the theme's extra large corner.
    ///   - paneTitle: What VoiceOver says as it enters the dialog.
    ///   - onDismissRequest: Called instead of setting `isPresented` false, for a dialog that has a
    ///     say in it.
    func expressiveDialog<Content: View>(
        isPresented: Binding<Bool>,
        usesPlatformWidth: Bool = true,
        dismissal: ExpressiveDialogDismissal = .all,
        colors: ExpressiveDialogColors = ExpressiveDialogColors(),
        shape: ExpressiveCornerShape? = nil,
        paneTitle: LocalizedStringKey = "Dialog",
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let content = content()
        return expressiveDialogWindow(
            isPresented: isPresented,
            width: ExpressiveDialogWidth(followsPlatform: usesPlatformWidth),
            dismissal: dismissal,
            paneTitle: paneTitle,
            onDismissRequest: onDismissRequest
        ) {
            ExpressiveDialogContainer(color: colors.container, contentColor: colors.content, shape: shape) {
                content
            }
        }
    }
}

// MARK: - The window

/// How wide a dialog may be. The content picks a width in between.
struct ExpressiveDialogWidth: Equatable {
    /// `DialogMinWidth` and `DialogMaxWidth`.
    var min: CGFloat = 280
    var max: CGFloat = 560
    /// Whether the platform has a say. See ``platformWidth(in:)``.
    var followsPlatform = true

    /// The width Android's own dialog theme gives a window's content, which Compose asks for unless
    /// `usePlatformDefaultWidth` is false: 320 on a phone, 440 on a small tablet and 580 on a large
    /// one. `config_prefDialogWidth`.
    static func platformWidth(in window: CGSize) -> CGFloat {
        let smallest = Swift.min(window.width, window.height)
        if smallest >= 600 { return 580 }
        return smallest >= 480 ? 440 : 320
    }

    /// The widest the content may be. Never more than the window has, whatever the minimum says.
    func limit(in window: CGSize) -> CGFloat {
        let platform = followsPlatform ? Self.platformWidth(in: window) : .infinity
        return Swift.min(max, platform, window.width)
    }
}

extension View {
    /// The window every dialog in the library is shown in: the scrim, the way in and out, what sends
    /// it away, and where it sits. It draws no container, so a date picker or a time picker brings
    /// its own. See ``ExpressiveDialogContainer`` for Material's.
    func expressiveDialogWindow<Content: View>(
        isPresented: Binding<Bool>,
        width: ExpressiveDialogWidth = ExpressiveDialogWidth(),
        maxHeight: CGFloat = .infinity,
        dismissal: ExpressiveDialogDismissal = .all,
        paneTitle: LocalizedStringKey = "Dialog",
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let content = content()
        let request = onDismissRequest ?? { isPresented.wrappedValue = false }
        return expressivePresentation(
            isPresented: isPresented,
            exitDuration: ExpressiveDialogMotion.exitDuration,
            onDismissRequest: { if dismissal.contains(.escape) { request() } }
        ) {
            ExpressiveDialogLayer(
                width: width,
                maxHeight: maxHeight,
                paneTitle: paneTitle,
                onOutsideTap: { if dismissal.contains(.outsideTap) { request() } },
                content: content
            )
        }
    }
}

/// How a dialog window comes and goes on Android.
///
/// Compose says nothing about it: a `Dialog` is a window, and the platform animates those. These are
/// the framework's `popup_enter_material` and `popup_exit_material`, with the dimming behind them,
/// checked against a recording of a phone frame by frame. They do not follow the motion scheme there
/// and do not here.
enum ExpressiveDialogMotion {
    static let enter = ExpressiveEasing.standard.animation(duration: 0.22)
    static let exit = ExpressiveEasing.standardAccelerate.animation(duration: 0.15)
    /// Rises into place from below, and goes on rising as it leaves.
    static let enterOffset: CGFloat = 20
    static let exitOffset: CGFloat = -10

    /// The dimming is a straight line, over six tenths of the window's own time.
    static let scrimEnter = Animation.linear(duration: 0.132)
    static let scrimExit = Animation.linear(duration: 0.09)
    /// `backgroundDimAmount`.
    static let scrimOpacity = 0.6

    /// Longer than the exit by the two frames it takes to begin, so that the end of it is seen.
    static let exitDuration: TimeInterval = 0.2
}

/// The dimming behind a dialog, and what a tap on it does.
struct ExpressiveDialogScrim: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressivePresentationIsVisible) private var isVisible

    var onTap: () -> Void = {}

    var body: some View {
        ExpressiveScrim(
            opacity: isVisible ? 1 : 0, color: colors.scrim.opacity(ExpressiveDialogMotion.scrimOpacity), action: onTap
        )
        .animation(isVisible ? ExpressiveDialogMotion.scrimEnter : ExpressiveDialogMotion.scrimExit, value: isVisible)
    }
}

private struct ExpressiveDialogLayer<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.expressivePresentationIsVisible) private var isVisible

    let width: ExpressiveDialogWidth
    let maxHeight: CGFloat
    let paneTitle: LocalizedStringKey
    let onOutsideTap: () -> Void
    let content: Content

    @State private var hasArrived = false

    var body: some View {
        ZStack {
            ExpressiveDialogScrim(onTap: onOutsideTap)

            // The safe area takes in the keyboard, so the dialog is centred in what is left above it.
            GeometryReader { proxy in
                ExpressiveDialogPlacement(width: width, maxHeight: maxHeight) {
                    content
                        .environment(\.expressiveDialogSpace, proxy.size)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text(paneTitle))
                        .accessibilityAddTraits(.isModal)
                        // A window that has been dismissed gets no more touches, though it can still be seen.
                        .allowsHitTesting(isVisible)
                        // Not nothing: what SwiftUI meets fully transparent it leaves out of the focus, and
                        // does not take in again when it has faded in.
                        .opacity(isVisible ? 1 : 0.01)
                        .offset(y: offset)
                        .animation(isVisible ? ExpressiveDialogMotion.enter : ExpressiveDialogMotion.exit, value: isVisible)
                }
            }
        }
        .onChange(of: isVisible) { if $0 { hasArrived = true } }
    }

    private var offset: CGFloat {
        if isVisible || reduceMotion { return 0 }
        return hasArrived ? ExpressiveDialogMotion.exitOffset : ExpressiveDialogMotion.enterOffset
    }
}

private struct ExpressiveDialogSpaceKey: EnvironmentKey {
    static let defaultValue: CGSize? = nil
}

extension EnvironmentValues {
    /// The space a dialog is shown in: the window, less the safe area and the keyboard. Nil outside one.
    /// ``ExpressiveDialogPlacement`` asks a dialog how high it would be, and one that is to be laid out
    /// for the height there is, as a time picker is on a phone on its side, has to know that before.
    var expressiveDialogSpace: CGSize? {
        get { self[ExpressiveDialogSpaceKey.self] }
        set { self[ExpressiveDialogSpaceKey.self] = newValue }
    }
}

/// Puts a dialog in the middle of the space there is, at the width its content asks for within the
/// limits it is given, and no taller than fits.
struct ExpressiveDialogPlacement: Layout {
    let width: ExpressiveDialogWidth
    var maxHeight: CGFloat = .infinity

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            let size = Self.size(of: subview, in: bounds.size, width: width, maxHeight: maxHeight)
            subview.place(
                at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                proposal: ProposedViewSize(size)
            )
        }
    }

    static func size(
        of content: LayoutSubview, in space: CGSize, width: ExpressiveDialogWidth, maxHeight: CGFloat
    ) -> CGSize {
        let limit = width.limit(in: space)
        let fitted = content.expressiveFittingWidth(min: min(width.min, limit), max: limit)
        let height = content.sizeThatFits(ProposedViewSize(width: fitted, height: nil)).height
        return CGSize(width: fitted, height: min(height, maxHeight, space.height))
    }
}

extension LayoutSubview {
    /// The width Compose's `sizeIn` arrives at: the content's own if there is room for it on one line,
    /// and all of the room if there is not. A SwiftUI `Text` that has wrapped reports the width of its
    /// longest line instead, and a container that went by that would change width with the words.
    func expressiveFittingWidth(min: CGFloat, max: CGFloat) -> CGFloat {
        guard sizeThatFits(.unspecified).width <= max else { return max }
        return Swift.min(Swift.max(sizeThatFits(ProposedViewSize(width: max, height: nil)).width, min), max)
    }
}

/// The surface a dialog is drawn on: `AlertDialogDefaults.containerColor` and `shape`.
///
/// It casts no shadow. The tokens name an elevation of level 3, and Compose passes `TonalElevation`,
/// which is 0, and no shadow at all: the scrim already sets the dialog apart.
struct ExpressiveDialogContainer<Content: View>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveCorners) private var corners

    var color: Color?
    var contentColor: Color?
    var shape: ExpressiveCornerShape?
    @ViewBuilder let content: Content

    var body: some View {
        let shape = shape ?? ExpressiveCornerShape(corners.extraLarge)
        ExpressiveDialogFill { content }
            .expressiveContentColor(contentColor ?? colors.onSurface)
            .background(color ?? colors.surfaceContainerHigh, in: shape)
            .clipShape(shape)
            // Whatever is not a control in here is still the dialog, not the scrim behind it.
            .contentShape(shape)
    }
}

/// Asks for what its content asks for, and then fills whatever it is given. A frame that fills would
/// ask for all of the width there is, and the shortest question would get the widest dialog.
///
/// ``ExpressiveDialogPlacement`` measures without a height and places with one, which is how the two
/// are told apart.
private struct ExpressiveDialogFill: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        if let width = proposal.width, let height = proposal.height, width.isFinite, height.isFinite {
            return CGSize(width: width, height: height)
        }
        return content.sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
