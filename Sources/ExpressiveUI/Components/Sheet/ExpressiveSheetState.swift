import SwiftUI

/// Where a bottom sheet is. Compose's `SheetValue`.
public enum ExpressiveSheetValue: Hashable, Sendable {
    /// Off the bottom of the screen.
    case hidden
    /// Half way up the screen, or at its peek height in a scaffold.
    case partiallyExpanded
    /// As tall as its content, up to the whole screen.
    case expanded
}

/// Where a bottom sheet is, where it is going, and the means of sending it somewhere. Compose's
/// `SheetState`.
///
/// Keep one as a `@StateObject` when the page needs to move the sheet or to know about it, and pass
/// it to ``SwiftUI/View/expressiveBottomSheet(isPresented:state:maxWidth:gesturesEnabled:shape:containerColor:contentColor:shadowElevation:scrimColor:insetEdges:dismissesOnScrimTap:dismissesOnEscape:labels:content:dragHandle:)``
/// or to ``ExpressiveBottomSheetScaffold``. A sheet with nothing to say needs none.
///
/// ```swift
/// @StateObject private var sheet = ExpressiveSheetState(enabledValues: [.hidden, .expanded])
///
/// Button("Done") { Task { await sheet.hide() } }
/// ```
///
/// Each of the four movements waits until the sheet has arrived, and returns false if it never did:
/// a finger caught it on the way, something else sent it elsewhere, or ``confirmValueChange`` said no.
@MainActor
public final class ExpressiveSheetState: ObservableObject {
    /// The value the sheet last came to rest at.
    @Published public private(set) var currentValue: ExpressiveSheetValue
    /// The value it is on its way to, or would go to if it were let go of now.
    @Published public private(set) var targetValue: ExpressiveSheetValue
    /// Whether the sheet is nearer to being on the screen than off it.
    @Published public private(set) var isVisible: Bool
    /// Whether it is moving because it was told to, as opposed to being dragged or settling.
    @Published public private(set) var isAnimationRunning = false

    /// The values the sheet can have. One without ``ExpressiveSheetValue/partiallyExpanded`` opens
    /// all the way, which is Compose's `skipPartiallyExpanded`.
    public let enabledValues: Set<ExpressiveSheetValue>

    /// Asked before the sheet takes on a value. Saying no sends a drag back to where it came from.
    public var confirmValueChange: (ExpressiveSheetValue) -> Bool {
        get { drag.confirmValueChange }
        set { drag.confirmValueChange = newValue }
    }

    private let positionalThreshold: CGFloat
    let drag: ExpressiveAnchoredDraggable<ExpressiveSheetValue>
    let position = ExpressiveDraggedPosition()
    /// The motion scheme of the page the sheet is on.
    var motion = ExpressiveMotionScheme.expressive
    /// How high the sheet was measured to be.
    var sheetHeight: CGFloat?

    /// - Parameters:
    ///   - initialValue: Where the sheet starts. Leave it at ``ExpressiveSheetValue/hidden`` for a
    ///     sheet that is presented, and start one in a scaffold at ``ExpressiveSheetValue/partiallyExpanded``.
    ///   - enabledValues: Has to include ``ExpressiveSheetValue/expanded`` and the initial value.
    ///   - positionalThreshold: How far a slow drag has to take the sheet from the position behind it
    ///     to go on to the next. `BottomSheetDefaults.PositionalThreshold`.
    public convenience init(
        initialValue: ExpressiveSheetValue = .hidden,
        enabledValues: Set<ExpressiveSheetValue> = [.hidden, .partiallyExpanded, .expanded],
        positionalThreshold: CGFloat = 56,
        confirmValueChange: @escaping (ExpressiveSheetValue) -> Bool = { _ in true }
    ) {
        self.init(
            initialValue: initialValue, enabledValues: enabledValues, positionalThreshold: positionalThreshold,
            confirmValueChange: confirmValueChange, clock: ExpressiveFrameClock()
        )
    }

    init(
        initialValue: ExpressiveSheetValue,
        enabledValues: Set<ExpressiveSheetValue>,
        positionalThreshold: CGFloat = ExpressiveSheetGeometry.positionalThreshold,
        confirmValueChange: @escaping (ExpressiveSheetValue) -> Bool,
        clock: ExpressiveFrameClock
    ) {
        precondition(enabledValues.contains(.expanded), "A sheet has to be able to expand")
        precondition(enabledValues.contains(initialValue), "The initial value has to be one of the enabled ones")
        self.enabledValues = enabledValues
        self.positionalThreshold = positionalThreshold
        drag = ExpressiveAnchoredDraggable(
            initialValue: initialValue, confirmValueChange: confirmValueChange, clock: clock
        )
        currentValue = initialValue
        targetValue = initialValue
        isVisible = initialValue != .hidden
        drag.onMove = { [weak self] in self?.reposition() }
        drag.onChange = { [weak self] in self?.publish() }
    }

    /// Whether there is an expanded position to go to. There is none before the sheet has a height.
    public var hasExpandedState: Bool { drag.anchors.contains(.expanded) }
    /// Whether there is a partially expanded position to go to.
    public var hasPartiallyExpandedState: Bool { drag.anchors.contains(.partiallyExpanded) }

    /// The distance from the top of the space the sheet moves in to the top of the sheet, or nil
    /// before it has been laid out.
    public var offset: CGFloat? { drag.offset }

    /// Opens the sheet all the way.
    @discardableResult
    public func expand() async -> Bool {
        await move(to: .expanded, with: motion.defaultSpatialSpring)
    }

    /// Takes the sheet to its partially expanded position. That has to be one of ``enabledValues``.
    @discardableResult
    public func partialExpand() async -> Bool {
        await move(to: .partiallyExpanded, with: motion.fastEffectsSpring)
    }

    /// Brings the sheet on screen: partially expanded where it can be, and expanded otherwise.
    @discardableResult
    public func show() async -> Bool {
        await move(to: hasPartiallyExpandedState ? .partiallyExpanded : .expanded, with: motion.defaultSpatialSpring)
    }

    /// Takes the sheet off the screen. ``ExpressiveSheetValue/hidden`` has to be one of
    /// ``enabledValues``. A sheet that was presented is dismissed by this.
    @discardableResult
    public func hide() async -> Bool {
        await move(to: .hidden, with: motion.fastEffectsSpring)
    }

    private func move(to value: ExpressiveSheetValue, with spring: ExpressiveSpring) async -> Bool {
        guard enabledValues.contains(value) else {
            assertionFailure("\(value) is not one of the sheet's enabled values")
            return false
        }
        guard confirmValueChange(value) else { return false }
        return await withCheckedContinuation { continuation in
            drag.animate(to: value, with: .spring(spring)) { continuation.resume(returning: $0) }
        }
    }

    /// Lets go of the sheet at `velocity`, with what Compose's `ModalBottomSheet` does near the
    /// bottom of the screen if `dampens`.
    func release(velocity: CGFloat, dampens: Bool, completion: @escaping () -> Void = {}) {
        var velocity = velocity
        if dampens {
            let floor = drag.anchors.position(of: .hidden)
            velocity = ExpressiveSheetGeometry.dampened(
                velocity: velocity, distanceToFloor: floor.map { $0 - (offset ?? $0) }
            )
        }
        drag.fling(
            velocity: velocity,
            behavior: ExpressiveFlingBehavior(
                positionalThreshold: { [positionalThreshold] _ in positionalThreshold },
                velocityThreshold: ExpressiveSheetGeometry.velocityThreshold,
                settle: .spring(motion.defaultSpatialSpring)
            )
        ) { _ in completion() }
    }

    // MARK: Being presented

    /// Comes on screen as soon as there is somewhere to come to. A sheet that starts out open is
    /// simply there.
    func arrive() {
        drag.onceLaidOut { [weak self] in
            guard let self, self.targetValue == .hidden else { return }
            Task { await self.show() }
        }
    }

    /// Goes because the page no longer wants it, which is not a question.
    func leave() {
        guard targetValue != .hidden else { return }
        drag.animate(to: .hidden, with: .spring(motion.fastEffectsSpring), insisting: true)
    }

    func reset() {
        drag.snap(to: .hidden, insisting: true)
    }

    /// What Android's back gesture does, and here the Escape key and VoiceOver's scrub: a sheet that is
    /// fully open goes back to half first. Compose's `settleToDismiss`.
    func back() {
        Task {
            if currentValue == .expanded, hasPartiallyExpandedState {
                await partialExpand()
            } else if enabledValues.contains(.hidden) {
                await hide()
            }
        }
    }

    func update(_ anchors: ExpressiveSheetGeometry.Anchors, target: ExpressiveSheetValue, animation: Animation?) {
        position.animation = animation
        drag.update(anchors, target: target)
        position.animation = nil
        reposition()
    }

    private func reposition() {
        guard let offset = drag.offset else { return }
        position.move(to: offset, overflow: max((drag.anchors.lowest ?? offset) - offset, 0))
    }

    private func publish() {
        if currentValue != drag.settledValue { currentValue = drag.settledValue }
        if targetValue != drag.targetValue { targetValue = drag.targetValue }
        if isVisible != (drag.currentValue != .hidden) { isVisible = drag.currentValue != .hidden }
        if isAnimationRunning != drag.isAnimationRunning { isAnimationRunning = drag.isAnimationRunning }
    }
}

/// Where something dragged is, for the views that are redrawn as it moves. It is apart from the
/// state so that only they are: a page that reads the state hears about it a few times in a movement,
/// and not once a frame.
@MainActor
final class ExpressiveDraggedPosition: ObservableObject {
    @Published private(set) var offset: CGFloat?
    /// How far a spring has carried it past the last anchor, where there would be a gap behind it.
    @Published private(set) var overflow: CGFloat = 0
    /// What the content that changed the anchors is itself changing with.
    var animation: Animation?

    func move(to offset: CGFloat, overflow: CGFloat = 0) {
        guard offset != self.offset || overflow != self.overflow else { return }
        withAnimation(self.offset == nil ? nil : animation) {
            self.offset = offset
            if overflow != self.overflow { self.overflow = overflow }
        }
    }
}
