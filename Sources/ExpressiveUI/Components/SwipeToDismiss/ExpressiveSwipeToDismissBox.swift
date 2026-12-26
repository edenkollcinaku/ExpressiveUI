import SwiftUI

/// A row that can be swiped away sideways, with something behind it that shows as it goes. Compose's
/// `SwipeToDismissBox`.
///
/// ```swift
/// ExpressiveSwipeToDismissBox { direction in
///     archive(message)
/// } content: {
///     ExpressiveListItem("Inbox")
/// } background: { swipe in
///     HStack {
///         Image(systemName: "archivebox")
///         Spacer()
///         Image(systemName: "trash")
///     }
///     .padding(.horizontal, 16)
///     .frame(maxWidth: .infinity, maxHeight: .infinity)
///     .background(swipe.dismissDirection == .settled ? .clear : colors.primaryContainer)
/// }
/// ```
///
/// A row goes when it is let go 56pt or more from where it was, or flicked. It takes the same 300ms
/// from there whatever the speed. Then `onDismiss` is called, and the row is still there, out of
/// sight, with its background showing: take it out of the list, or bring it back with
/// ``ExpressiveSwipeToDismissState/reset()``.
///
/// The background is always there, so it would show in the round corners of a row at rest. Leave it
/// clear until there is a direction.
///
/// Only a sideways movement is taken from a scroll view around it, and only in a direction that is
/// turned on.
public struct ExpressiveSwipeToDismissBox<Content: View, Background: View>: View {
    @StateObject private var ownState = ExpressiveSwipeToDismissState()

    private let state: ExpressiveSwipeToDismissState?
    private let configuration: ExpressiveSwipeToDismissConfiguration
    private let content: Content
    private let background: (ExpressiveSwipeToDismissState) -> Background

    /// - Parameters:
    ///   - state: Where the row is, to move it from code or to watch it. The box keeps its own if
    ///     there is none.
    ///   - dismissesFromStart: Whether the row can be swiped in the reading direction.
    ///   - dismissesFromEnd: Whether it can be swiped the other way.
    ///   - isGestureEnabled: Whether a finger can move it at all. Code always can. `disabled(_:)` on the box
    ///     stops the finger too, and greys the content.
    ///   - startToEndLabel: What VoiceOver calls dismissing it in the reading direction. Say what it
    ///     does, such as "Archive". Left out, it is "Swipe right", or left in a right-to-left layout.
    ///   - endToStartLabel: The same for the other direction.
    ///   - positionalThreshold: How far a slow swipe has to go to count, given the row's width.
    ///   - confirmDismissal: Asked as the finger lifts, and before VoiceOver dismisses the row.
    ///     Return false and the row goes back.
    ///   - onDismiss: The row has gone, in this direction.
    ///   - content: The row.
    ///   - background: What is behind it, as large as the row is. It is given the state so that it can
    ///     follow the swipe.
    public init(
        state: ExpressiveSwipeToDismissState? = nil,
        dismissesFromStart: Bool = true,
        dismissesFromEnd: Bool = true,
        isGestureEnabled: Bool = true,
        startToEndLabel: LocalizedStringKey? = nil,
        endToStartLabel: LocalizedStringKey? = nil,
        positionalThreshold: @escaping (CGFloat) -> CGFloat = { _ in 56 },
        confirmDismissal: @escaping (ExpressiveSwipeToDismissValue) -> Bool = { _ in true },
        onDismiss: @escaping (ExpressiveSwipeToDismissValue) -> Void = { _ in },
        @ViewBuilder content: () -> Content,
        @ViewBuilder background: @escaping (ExpressiveSwipeToDismissState) -> Background
    ) {
        self.state = state
        configuration = ExpressiveSwipeToDismissConfiguration(
            dismissesFromStart: dismissesFromStart, dismissesFromEnd: dismissesFromEnd,
            isGestureEnabled: isGestureEnabled,
            startToEndLabel: startToEndLabel, endToStartLabel: endToStartLabel,
            positionalThreshold: positionalThreshold,
            confirmDismissal: confirmDismissal, onDismiss: onDismiss
        )
        self.content = content()
        self.background = background
    }

    public var body: some View {
        ExpressiveSwipeToDismissRow(
            state: state ?? ownState, configuration: configuration, content: content, background: background
        )
    }
}

private struct ExpressiveSwipeToDismissConfiguration {
    let dismissesFromStart: Bool
    let dismissesFromEnd: Bool
    let isGestureEnabled: Bool
    let startToEndLabel: LocalizedStringKey?
    let endToStartLabel: LocalizedStringKey?
    let positionalThreshold: (CGFloat) -> CGFloat
    let confirmDismissal: (ExpressiveSwipeToDismissValue) -> Bool
    let onDismiss: (ExpressiveSwipeToDismissValue) -> Void
}

private struct ExpressiveSwipeToDismissRow<Content: View, Background: View>: View {
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.isEnabled) private var isEnabled
    @ObservedObject var state: ExpressiveSwipeToDismissState
    let configuration: ExpressiveSwipeToDismissConfiguration
    let content: Content
    let background: (ExpressiveSwipeToDismissState) -> Background

    private var isRightToLeft: Bool { layoutDirection == .rightToLeft }
    /// `disabled(_:)` does not reach a UIKit recogniser by itself.
    private var canBeSwiped: Bool {
        isEnabled && configuration.isGestureEnabled && state.settledValue == .settled
    }

    var body: some View {
        content
            // On the row and not on the whole, which is twice as wide once the row has gone.
            .modifier(actions)
            .modifier(
                ExpressiveSwipeOffset(
                    offset: state.anchors == nil ? nil : state.offset,
                    value: state.currentValue
                )
            )
            .expressiveAccessibilityHidden(state.settledValue != .settled)
            .background {
                background(state)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // Reachable once the row has gone, in case there is a way back in it. As a
                    // container, or a plain colour would be a nameless element.
                    .accessibilityElement(children: .contain)
                    .expressiveAccessibilityHidden(state.settledValue == .settled)
            }
            .background { measure }
            .background { clock }
            .modifier(swipe)
            .onChange(of: state.settledValue) { _ in report() }
    }

    private func report() {
        if let direction = state.takeDismissal() { configuration.onDismiss(direction) }
    }

    /// Tells the state that there is a row, and how wide it is, which is how far it has to go.
    private var measure: some View {
        GeometryReader { proxy in
            let anchors = ExpressiveSwipeToDismissAnchors(
                width: proxy.size.width,
                dismissesStartToEnd: configuration.dismissesFromStart,
                dismissesEndToStart: configuration.dismissesFromEnd
            )
            Color.clear
                .onAppear { state.updateAnchors(anchors) }
                .onChange(of: anchors) { state.updateAnchors($0) }
        }
        .onAppear {
            state.setVisible(true)
            report()
        }
        .onDisappear { state.setVisible(false) }
        // A box can be given another state, which has to be told all of it again.
        .id(ObjectIdentifier(state))
    }

    /// The row is animated by hand, one frame at a time, because everything about it can be read on
    /// its way: a SwiftUI animation only knows where it started and where it ends.
    @ViewBuilder private var clock: some View {
        if state.movement != nil {
            TimelineView(.animation) { timeline in
                Color.clear
                    .onAppear { state.advance(to: timeline.date) }
                    .onChange(of: timeline.date) { state.advance(to: $0) }
            }
            .accessibilityHidden(true)
        }
    }

    private var swipe: ExpressiveSwipeGesture {
        ExpressiveSwipeGesture(
            isEnabled: canBeSwiped,
            canBegin: { [isRightToLeft, configuration] isRightwards in
                isRightwards != isRightToLeft
                    ? configuration.dismissesFromStart || state.offset < 0
                    : configuration.dismissesFromEnd || state.offset > 0
            },
            onBegin: {
                state.beginDrag()
                return state.offset * (isRightToLeft ? -1 : 1)
            },
            onChange: { state.drag(to: $0 * (isRightToLeft ? -1 : 1)) },
            onEnd: { [isRightToLeft, configuration] velocity in
                state.endDrag(
                    velocity: velocity * (isRightToLeft ? -1 : 1),
                    threshold: configuration.positionalThreshold,
                    confirm: configuration.confirmDismissal
                )
            }
        )
    }

    private var actions: ExpressiveSwipeActions {
        let right: LocalizedStringKey = "Swipe right"
        let left: LocalizedStringKey = "Swipe left"
        return ExpressiveSwipeActions(
            startToEnd: canBeSwiped && configuration.dismissesFromStart
                ? configuration.startToEndLabel ?? (isRightToLeft ? left : right) : nil,
            endToStart: canBeSwiped && configuration.dismissesFromEnd
                ? configuration.endToStartLabel ?? (isRightToLeft ? right : left) : nil
        ) { direction in
            if configuration.confirmDismissal(direction) { state.dismiss(direction) }
        }
    }
}

/// Moves the row. Until its width is known, a row that starts out dismissed is moved by however wide
/// it turns out to be, so that it is not in its place for a frame.
///
/// All of it is in the reading direction, which is how SwiftUI takes a geometry effect: it mirrors
/// them from right to left, as it does an `offset`.
private struct ExpressiveSwipeOffset: GeometryEffect {
    let offset: CGFloat?
    let value: ExpressiveSwipeToDismissValue

    func effectValue(size: CGSize) -> ProjectionTransform {
        let anchors = ExpressiveSwipeToDismissAnchors(width: size.width)
        let x = offset ?? anchors.position(of: value) ?? 0
        return ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
    }
}

/// The swipes, for somebody who cannot make them. Compose leaves these to the app.
private struct ExpressiveSwipeActions: ViewModifier {
    let startToEnd: LocalizedStringKey?
    let endToStart: LocalizedStringKey?
    let dismiss: (ExpressiveSwipeToDismissValue) -> Void

    func body(content: Content) -> some View {
        // They are read out from the last to the first.
        content.accessibilityActions {
            if let endToStart { Button(endToStart) { dismiss(.endToStart) } }
            if let startToEnd { Button(startToEnd) { dismiss(.startToEnd) } }
        }
    }
}
