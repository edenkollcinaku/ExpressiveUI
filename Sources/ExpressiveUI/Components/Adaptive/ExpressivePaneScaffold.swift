import SwiftUI

/// A list, and beside it or in its place what was picked from it. Compose's
/// `NavigableListDetailPaneScaffold`.
///
/// ```swift
/// @StateObject private var navigator = ExpressivePaneNavigator<Mail.ID>(startingAt: .list)
///
/// ExpressiveListDetailScaffold(navigator: navigator) {
///     Inbox { mail in navigator.navigate(to: .detail, item: mail.id) }
/// } detail: { mail in
///     if let mail { MailPage(mail) } else { Text("Pick a mail") }
/// }
/// ```
///
/// On a phone there is one pane at a time, from 840pt on two, and from 1200pt on three. A pane that
/// goes and comes back is as it was left, down to where it was scrolled to and what was being typed.
///
/// Each pane is laid out from the top, against its leading edge. It is built the first time it is on
/// the screen.
public struct ExpressiveListDetailScaffold<Item: Hashable, List: View, Detail: View, Extra: View>: View {
    @ObservedObject private var navigator: ExpressivePaneNavigator<Item>
    private let options: ExpressivePaneOptions
    private let list: () -> List
    private let detail: (Item?) -> Detail
    private let extra: (Item?) -> Extra

    /// - Parameters:
    ///   - directive: How many panes there is room for in which window. The other one there is is
    ///     ``ExpressivePaneDirective/dense(for:)``.
    ///   - sizes: What a pane would like to have instead of the directive's 360pt, or 412 in a large
    ///     window. The width that is left over goes to the detail.
    ///   - reflow: The panes that go under another one when there is one column and height for two,
    ///     each with the one it goes under. None do unless told to.
    ///   - isResizable: Puts a handle between two panes, which moves the line between them.
    ///   - anchors: Where that line comes to rest when it is let go of. Without any it stays where it is.
    ///   - handleLabel: What VoiceOver calls the handle.
    ///   - detail: Gets the item it was navigated to with, or nil if nothing has been picked.
    ///   - extra: A third pane, for more about the detail. It gets an item of its own.
    public init(
        navigator: ExpressivePaneNavigator<Item>,
        directive: @escaping (ExpressiveWindowSizeClass) -> ExpressivePaneDirective = ExpressivePaneDirective.standard(for:),
        sizes: [ExpressivePaneRole: ExpressivePaneSize] = [:],
        reflow: [ExpressivePaneRole: ExpressivePaneRole] = [:],
        isResizable: Bool = false,
        anchors: [ExpressivePaneSplit] = [],
        handleLabel: LocalizedStringKey = "Resize panes",
        @ViewBuilder list: @escaping () -> List,
        @ViewBuilder detail: @escaping (Item?) -> Detail,
        @ViewBuilder extra: @escaping (Item?) -> Extra
    ) {
        self.navigator = navigator
        options = ExpressivePaneOptions(
            directive: directive, sizes: sizes, reflow: reflow, isResizable: isResizable, anchors: anchors,
            handleLabel: handleLabel
        )
        self.list = list
        self.detail = detail
        self.extra = extra
    }

    public var body: some View {
        ExpressivePaneScaffold(
            navigator: navigator, order: [.list, .detail, .extra], options: options,
            primary: detail(navigator.item(in: .detail)), secondary: list(), tertiary: extra(navigator.item(in: .extra))
        )
    }
}

public extension ExpressiveListDetailScaffold where Extra == EmptyView {
    /// With no third pane, which leaves the other two a large window to themselves.
    init(
        navigator: ExpressivePaneNavigator<Item>,
        directive: @escaping (ExpressiveWindowSizeClass) -> ExpressivePaneDirective = ExpressivePaneDirective.standard(for:),
        sizes: [ExpressivePaneRole: ExpressivePaneSize] = [:],
        reflow: [ExpressivePaneRole: ExpressivePaneRole] = [:],
        isResizable: Bool = false,
        anchors: [ExpressivePaneSplit] = [],
        handleLabel: LocalizedStringKey = "Resize panes",
        @ViewBuilder list: @escaping () -> List,
        @ViewBuilder detail: @escaping (Item?) -> Detail
    ) {
        self.init(
            navigator: navigator, directive: directive, sizes: sizes, reflow: reflow, isResizable: isResizable,
            anchors: anchors, handleLabel: handleLabel, list: list, detail: detail, extra: { _ in EmptyView() }
        )
    }
}

/// What the app is about, and beside it or under it something that helps with it. Compose's
/// `NavigableSupportingPaneScaffold`.
///
/// ```swift
/// @StateObject private var navigator = ExpressivePaneNavigator<Never>(startingAt: .main)
///
/// ExpressiveSupportingPaneScaffold(navigator: navigator) {
///     Document(onComments: { navigator.navigate(to: .supporting) })
/// } supporting: { _ in
///     Comments()
/// }
/// ```
///
/// It is ``ExpressiveListDetailScaffold`` with the panes the other way round, and with one more rule:
/// where there is one column in a window of 900pt or more in height, the supporting pane is under the main one.
public struct ExpressiveSupportingPaneScaffold<Item: Hashable, Main: View, Supporting: View, Extra: View>: View {
    @ObservedObject private var navigator: ExpressivePaneNavigator<Item>
    private let options: ExpressivePaneOptions
    private let main: () -> Main
    private let supporting: (Item?) -> Supporting
    private let extra: (Item?) -> Extra

    /// - Parameters:
    ///   - directive: How many panes there is room for in which window. The other one there is is
    ///     ``ExpressivePaneDirective/dense(for:)``.
    ///   - sizes: What a pane would like to have instead of the directive's 360pt, or 412 in a large
    ///     window. The width that is left over goes to the main pane.
    ///   - reflow: The panes that go under another one when there is one column and height for two,
    ///     each with the one it goes under.
    ///   - isResizable: Puts a handle between two panes, which moves the line between them.
    ///   - anchors: Where that line comes to rest when it is let go of. Without any it stays where it is.
    ///   - handleLabel: What VoiceOver calls the handle.
    ///   - supporting: Gets the item it was navigated to with, if there was one.
    ///   - extra: A third pane. It gets an item of its own.
    public init(
        navigator: ExpressivePaneNavigator<Item>,
        directive: @escaping (ExpressiveWindowSizeClass) -> ExpressivePaneDirective = ExpressivePaneDirective.standard(for:),
        sizes: [ExpressivePaneRole: ExpressivePaneSize] = [:],
        reflow: [ExpressivePaneRole: ExpressivePaneRole] = [.supporting: .main],
        isResizable: Bool = false,
        anchors: [ExpressivePaneSplit] = [],
        handleLabel: LocalizedStringKey = "Resize panes",
        @ViewBuilder main: @escaping () -> Main,
        @ViewBuilder supporting: @escaping (Item?) -> Supporting,
        @ViewBuilder extra: @escaping (Item?) -> Extra
    ) {
        self.navigator = navigator
        options = ExpressivePaneOptions(
            directive: directive, sizes: sizes, reflow: reflow, isResizable: isResizable, anchors: anchors,
            handleLabel: handleLabel
        )
        self.main = main
        self.supporting = supporting
        self.extra = extra
    }

    public var body: some View {
        ExpressivePaneScaffold(
            navigator: navigator, order: [.main, .supporting, .extra], options: options,
            primary: main(), secondary: supporting(navigator.item(in: .supporting)),
            tertiary: extra(navigator.item(in: .extra))
        )
    }
}

public extension ExpressiveSupportingPaneScaffold where Extra == EmptyView {
    /// With no third pane, which leaves the other two a large window to themselves.
    init(
        navigator: ExpressivePaneNavigator<Item>,
        directive: @escaping (ExpressiveWindowSizeClass) -> ExpressivePaneDirective = ExpressivePaneDirective.standard(for:),
        sizes: [ExpressivePaneRole: ExpressivePaneSize] = [:],
        reflow: [ExpressivePaneRole: ExpressivePaneRole] = [.supporting: .main],
        isResizable: Bool = false,
        anchors: [ExpressivePaneSplit] = [],
        handleLabel: LocalizedStringKey = "Resize panes",
        @ViewBuilder main: @escaping () -> Main,
        @ViewBuilder supporting: @escaping (Item?) -> Supporting
    ) {
        self.init(
            navigator: navigator, directive: directive, sizes: sizes, reflow: reflow, isResizable: isResizable,
            anchors: anchors, handleLabel: handleLabel, main: main, supporting: supporting, extra: { _ in EmptyView() }
        )
    }
}

// MARK: - What the two have in common

struct ExpressivePaneOptions {
    var directive: (ExpressiveWindowSizeClass) -> ExpressivePaneDirective
    var sizes: [ExpressivePaneRole: ExpressivePaneSize]
    var reflow: [ExpressivePaneRole: ExpressivePaneRole]
    var isResizable: Bool
    var anchors: [ExpressivePaneSplit]
    var handleLabel: LocalizedStringKey
}

/// Compose's `ThreePaneScaffold`.
private struct ExpressivePaneScaffold<Item: Hashable, Primary: View, Secondary: View, Tertiary: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.expressiveMeasuredWindow) private var measured
    @ObservedObject var navigator: ExpressivePaneNavigator<Item>
    let order: [ExpressivePaneRole]
    let options: ExpressivePaneOptions
    let primary: Primary
    let secondary: Secondary
    let tertiary: Tertiary

    var body: some View {
        GeometryReader { proxy in
            let window = measured ?? ExpressiveWindowSizeClass(proxy)
            let rules = ExpressivePaneRules(
                // No third pane, no room for one.
                order: order.filter { $0 != .tertiary || Tertiary.self != EmptyView.self },
                directive: options.directive(window).usable, reflow: options.reflow
            )
            ExpressivePanes(
                motion: navigator.motion,
                context: ExpressivePaneMotion.Context(
                    arrangement: ExpressivePaneArrangement(navigator.history.lazy.map(\.pane), by: rules),
                    rules: rules, sizes: options.sizes, split: navigator.split, anchors: options.anchors,
                    size: proxy.size, insets: proxy.safeAreaInsets, isAnimated: !reduceMotion
                ),
                handleLabel: options.isResizable ? options.handleLabel : nil,
                primary: primary, secondary: secondary, tertiary: tertiary
            )
            .environment(\.expressiveMeasuredWindow, window)
            .onAppear {
                navigator.motion.isAway = false
                if navigator.rules != rules { navigator.rules = rules }
            }
            .onDisappear { navigator.motion.isAway = true }
            .onChange(of: rules) { navigator.rules = $0 }
        }
        .expressiveEscape(isActive: navigator.canGoBack) { navigator.goBack() }
        .expressiveSwipeBack(isActive: navigator.canGoBack) { navigator.goBack() }
        .onChange(of: navigator.current) { [arrangement = navigator.arrangement] destination in
            if !arrangement.shows(destination.pane) { Self.moveVoiceOver() }
        }
    }

    /// What VoiceOver was reading has gone, and it stays where that was until it is told that there is
    /// something else to read.
    private static func moveVoiceOver() {
        #if canImport(UIKit)
        UIAccessibility.post(notification: .screenChanged, argument: nil)
        #endif
    }
}

/// The panes in their places. This is what is drawn again on every frame of a movement, and what is in
/// the panes is not.
private struct ExpressivePanes<Primary: View, Secondary: View, Tertiary: View>: View {
    @Environment(\.expressiveMotion) private var theme
    @Environment(\.layoutDirection) private var layoutDirection
    @ObservedObject var motion: ExpressivePaneMotion
    let context: ExpressivePaneMotion.Context
    let handleLabel: LocalizedStringKey?
    let primary: Primary
    let secondary: Secondary
    let tertiary: Tertiary

    var body: some View {
        let _ = motion.update(context)
        ExpressivePanesLayout {
            pane(.primary, primary)
            pane(.secondary, secondary)
            pane(.tertiary, tertiary)
            if let handleLabel, let x = motion.handle { handle(handleLabel, at: x) }
        }
    }

    @ViewBuilder
    private func pane(_ role: ExpressivePaneRole, _ content: some View) -> some View {
        if motion.built.contains(role) {
            let pane = motion.pane(role)
            let isShown = context.arrangement.shows(role)
            let clip = clip(of: pane)
            content
                .frame(width: pane.content.width, height: pane.content.height, alignment: .topLeading)
                .frame(width: pane.frame.width, height: pane.frame.height, alignment: .topLeading)
                .clipShape(clip)
                .opacity(pane.isVisible ? 1 : 0)
                // A field that is being typed in lets go of the keyboard, and shortcuts stop working.
                .disabled(!pane.isVisible)
                .allowsHitTesting(isShown)
                .expressiveFocusSection()
                .accessibilityElement(children: .contain)
                .expressiveAccessibilityHidden(!isShown || !pane.isVisible)
                // Out here and not beside the clip. Within the container it becomes the frame that VoiceOver
                // is given for whatever has no shape of its own, once the pane has moved.
                .contentShape(.interaction, clip)
                .layoutValue(key: ExpressivePaneFrameKey.self, value: pane.frame)
                // A pane that leaves goes under the others.
                .zIndex(isShown ? 1 : 0)
                .transition(.identity)
        }
    }

    /// What is wider than its pane, because the line has been dragged over it, ends at the edge. A
    /// background that goes on under the status bar or beside the camera does not.
    private func clip(of pane: ExpressivePaneMotion.Pane) -> ExpressivePaneClip {
        var insets = context.insets
        if pane.frame.minX > 0 { insets.leading = 0 }
        if pane.frame.maxX < context.size.width { insets.trailing = 0 }
        return ExpressivePaneClip(insets: insets)
    }

    private func handle(_ label: LocalizedStringKey, at x: CGFloat) -> some View {
        let direction: CGFloat = layoutDirection == .leftToRight ? 1 : -1
        let width = Self.touchWidth(at: x, in: context.size.width)
        return ExpressiveVerticalDragHandle(isDragged: motion.isHeld)
            .frame(width: width)
            .contentShape(Rectangle())
            .expressiveDrag(
                .horizontal,
                ExpressiveDragTarget(
                    isEnabled: { true },
                    catchesTouches: { [motion] in motion.isSettling },
                    hold: { [motion] in motion.hold() },
                    move: { [motion] in motion.drag(by: $0 * direction) * direction },
                    release: { [motion] in motion.release(velocity: $0 * direction) },
                    hasRoom: { (true, true) }
                )
            )
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text(motion.share, format: .percent.precision(.fractionLength(0))))
            .accessibilityAdjustableAction { motion.step(forwards: $0 == .increment) }
            .opacity(motion.isMoving ? 0 : 1)
            .allowsHitTesting(!motion.isMoving)
            .animation(motion.isMoving ? nil : theme.defaultEffects, value: motion.isMoving)
            .layoutValue(
                key: ExpressivePaneFrameKey.self,
                value: CGRect(x: x - width / 2, y: 0, width: width, height: context.size.height)
            )
            .zIndex(2)
    }

    /// 48pt, or as much more as it takes for 48 of them to be on the screen.
    static func touchWidth(at x: CGFloat, in width: CGFloat) -> CGFloat {
        let target: CGFloat = 48
        return max(target, 2 * (target - min(x, width - x)))
    }
}

extension View {
    /// Lets Tab go through all of this before it goes on to what is beside it. By itself a Mac goes from
    /// line to line, back and forth between two panes.
    func expressiveFocusSection() -> some View {
        #if os(macOS)
        focusSection()
        #else
        self
        #endif
    }
}

private struct ExpressivePaneFrameKey: LayoutValueKey {
    static let defaultValue = CGRect.zero
}

/// Puts each view in the frame it asks for, in the middle of it if it is smaller. The system turns it
/// round in a right-to-left layout.
private struct ExpressivePanesLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            let frame = subview[ExpressivePaneFrameKey.self]
            subview.place(
                at: CGPoint(x: bounds.minX + frame.midX, y: bounds.minY + frame.midY), anchor: .center,
                proposal: ProposedViewSize(frame.size)
            )
        }
    }
}

private struct ExpressivePaneClip: Shape {
    /// How much further it goes on each side.
    var insets: EdgeInsets

    func path(in rect: CGRect) -> Path {
        Path(
            CGRect(
                x: rect.minX - insets.leading, y: rect.minY - insets.top,
                width: rect.width + insets.leading + insets.trailing, height: rect.height + insets.top + insets.bottom
            )
        )
    }

    @available(iOS 17.0, macOS 14.0, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }
}
