import SwiftUI

/// A button's place in a group. The group puts it in the environment, and the button's container and
/// label read it: inside a group a button is as wide as it is told to be, and says when it is pressed.
struct ExpressiveButtonGroupCell: Equatable {
    /// What the group's layout has to know about one button.
    struct Traits: LayoutValueKey {
        static let defaultValue = Traits()

        /// Its share of the room the others leave. Nil for as much as its label needs.
        var weight: CGFloat?
        /// The most of its width it gives up to a neighbour. Nil for a button whose width stays as it
        /// is, whoever is pressed.
        var limit: CGFloat?
    }

    let presses: ExpressiveButtonGroupPresses
    let index: Int
    /// The least a button asks for. It is still given less while a neighbour is pressed.
    let minimumWidth: CGFloat

    /// How wide the button is at rest, if `width` is what the group has given it. Nil for anything else.
    ///
    /// A button in a sheet that this one opens is in the environment of the group as well, and so are two
    /// buttons in one place. The width they are offered is another, and they are as wide as anywhere.
    func restingWidth(whenGiven width: CGFloat) -> CGFloat? {
        presses.widths.resting(of: index, whenGiven: width)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.presses === rhs.presses && lhs.index == rhs.index && lhs.minimumWidth == rhs.minimumWidth
    }
}

private struct ExpressiveButtonGroupCellKey: EnvironmentKey {
    static let defaultValue: ExpressiveButtonGroupCell? = nil
}

private struct ExpressiveIconButtonGivesWayKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Set inside a button group.
    var expressiveButtonGroupCell: ExpressiveButtonGroupCell? {
        get { self[ExpressiveButtonGroupCellKey.self] }
        set { self[ExpressiveButtonGroupCellKey.self] = newValue }
    }

    /// Whether an icon button is narrower where there is less room than it wants. Every one is in
    /// Compose, where `Modifier.size` gives in to the constraints. Here it is only a group's overflow
    /// indicator, which has to make do with what the buttons leave.
    var expressiveIconButtonGivesWay: Bool {
        get { self[ExpressiveIconButtonGivesWayKey.self] }
        set { self[ExpressiveIconButtonGivesWayKey.self] = newValue }
    }
}

public extension View {
    /// Widens this view in its ``ExpressiveButtonGroup`` for as long as `isPressed` is true. Compose's
    /// `Modifier.animateWidth`.
    ///
    /// This library's own buttons say so themselves. It is for a button style of your own in an
    /// ``ExpressiveButtonGroupItem/custom(weight:compressionLimit:menuItem:content:)``, and does nothing
    /// anywhere else.
    func expressiveAnimatesWidth(isPressed: Bool) -> some View {
        modifier(ExpressiveGroupPressReporter(isPressed: isPressed))
    }
}

private struct ExpressiveGroupPressReporter: ViewModifier {
    @Environment(\.expressiveButtonGroupCell) private var cell

    let isPressed: Bool

    func body(content: Content) -> some View {
        content.preference(key: ExpressiveGroupPressKey.self, value: cell != nil && isPressed)
    }
}

/// Whether something in an item of a group is held. A preference, because it goes no further than the
/// screen that the item is on. The environment goes along into a sheet that the item opens, and a button
/// there would widen the one behind it.
private struct ExpressiveGroupPressKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension View {
    /// Makes this view one of a group: it is told its place, and the group is told when it is held.
    func expressiveButtonGroupCell(_ cell: ExpressiveButtonGroupCell) -> some View {
        environment(\.expressiveButtonGroupCell, cell)
            .onPreferenceChange(ExpressiveGroupPressKey.self) { [presses = cell.presses, index = cell.index] isPressed in
                MainActor.assumeIsolated { presses.set(index, isPressed: isPressed) }
            }
            // A group inside an item of another one has presses of its own.
            .transformPreference(ExpressiveGroupPressKey.self) { $0 = false }
            .onDisappear { cell.presses.set(cell.index, isPressed: false) }
    }
}

// MARK: - Presses

/// Which buttons of a group are held, and which are wide on account of it. `EnlargeOnPressNode`.
///
/// They are not the same. A tap is over before the spring has gone anywhere, so a button goes on
/// widening until it is three quarters of the way, and only then turns back. Its corners do not wait.
@MainActor
final class ExpressiveButtonGroupPresses: ObservableObject {
    /// The buttons on their way to their full width, or there.
    @Published private(set) var widened: Set<Int> = []

    nonisolated let widths = ExpressiveButtonGroupWidths()

    private var pressed: Set<Int> = []
    private var progress = ExpressivePressProgress.zero
    private var giveUp: [Int: DispatchWorkItem] = [:]

    /// `waitUntil { pressedAnimatable.value > 0.75f }`.
    private static let turningPoint = 0.75
    /// `MaxWaitTimeMillis`: the longest a button waits to get there.
    private let longestWait: TimeInterval

    init(longestWait: TimeInterval = 1) {
        self.longestWait = longestWait
    }

    func set(_ index: Int, isPressed: Bool) {
        if isPressed {
            pressed.insert(index)
            giveUp.removeValue(forKey: index)?.cancel()
            widened.insert(index)
        } else if pressed.remove(index) != nil {
            guard progress[index] <= Self.turningPoint else {
                widened.remove(index)
                return
            }
            let work = DispatchWorkItem { [weak self] in self?.narrow(index) }
            giveUp[index] = work
            DispatchQueue.main.asyncAfter(deadline: .now() + longestWait, execute: work)
        }
    }

    /// Where the widths have got to, on every frame.
    func reach(_ progress: ExpressivePressProgress) {
        self.progress = progress
        for index in widened.subtracting(pressed) where progress[index] > Self.turningPoint {
            narrow(index)
        }
    }

    private func narrow(_ index: Int) {
        giveUp.removeValue(forKey: index)?.cancel()
        guard !pressed.contains(index) else { return }
        widened.remove(index)
    }
}

/// How wide the buttons of a group are, on this frame and while nothing is pressed.
///
/// The group's layout writes it down and the labels inside the buttons read it, in the same pass. A
/// layout tells its views one width, which here is the one for this frame, and a label that went by that
/// would move a word to the next line because the button beside it is held.
final class ExpressiveButtonGroupWidths: @unchecked Sendable {
    // SwiftUI is free to lay out away from the main thread.
    private let lock = NSLock()
    private var measured: [CGFloat] = []
    private var resting: [CGFloat] = []
    private var current: [CGFloat] = []

    /// Before the group asks its buttons how tall they are. A stack measures a group at widths that it
    /// does not get, so this says nothing about the buttons on the screen.
    func measure(_ widths: [CGFloat]) {
        lock.lock()
        defer { lock.unlock() }
        measured = widths
    }

    /// Before the group puts its buttons in their places.
    func place(_ current: [CGFloat], atRest resting: [CGFloat]) {
        lock.lock()
        defer { lock.unlock() }
        (self.current, self.resting) = (current, resting)
    }

    func resting(of index: Int, whenGiven width: CGFloat) -> CGFloat? {
        lock.lock()
        defer { lock.unlock() }
        for (given, atRest) in [(current, resting), (resting, resting), (measured, measured)]
        where given.indices.contains(index) && atRest.indices.contains(index) && abs(given[index] - width) < 0.01 {
            return atRest[index]
        }
        return nil
    }
}

/// Tells a group how far its presses have got. SwiftUI animates the numbers, and this is the one place
/// that sees them go by.
struct ExpressivePressProgressReader: ViewModifier, Animatable {
    var progress: ExpressivePressProgress
    let presses: ExpressiveButtonGroupPresses

    var animatableData: ExpressivePressProgress {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.onChange(of: progress) { presses.reach($0) }
    }
}

// MARK: - Layout inside a cell

/// Makes a button's label as wide as the group says, without squeezing what is in it.
///
/// The words keep their size and their line while the button is narrower than at rest: they stay where
/// they start and run into the padding after them. In a wider one they are in the middle.
struct ExpressiveButtonGroupCellContent: Layout {
    let cell: ExpressiveButtonGroupCell
    /// An icon by itself is in the middle of a narrower button as well.
    var isCentred = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        // What the group asks before it shares out the room.
        guard let width = proposal.width else { return natural(content) }
        guard let resting = restingWidth(of: content, whenGiven: width) else { return content.sizeThatFits(proposal) }
        let size = content.sizeThatFits(ProposedViewSize(width: resting, height: nil))
        return CGSize(width: width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let content = subviews.first else { return }
        let resting = proposal.width.flatMap { restingWidth(of: content, whenGiven: $0) }
        let offer = resting.map { ProposedViewSize(width: $0, height: nil) } ?? proposal
        let size = content.sizeThatFits(offer)
        let spare = bounds.width - size.width
        let x = bounds.minX + (isCentred ? spare : max(spare, 0)) / 2
        content.place(at: CGPoint(x: x, y: bounds.midY - size.height / 2), proposal: offer)
    }

    /// As wide as the button is by itself, and no less than the group reserves for it.
    private func natural(_ content: LayoutSubview) -> CGSize {
        let size = content.sizeThatFits(.unspecified)
        return CGSize(width: max(size.width, cell.minimumWidth), height: size.height)
    }

    /// SwiftUI goes on to place a button in the width that it asks for, while the group is still asking and
    /// has nothing written down, and does not ask again. So that width is the button's own at any time.
    private func restingWidth(of content: LayoutSubview, whenGiven width: CGFloat) -> CGFloat? {
        if let resting = cell.restingWidth(whenGiven: width) { return resting }
        return abs(natural(content).width - width) < 0.01 ? width : nil
    }
}

/// The place of a view that the group did not make. It is offered the width, and is in the middle if it
/// does not take it.
struct ExpressiveButtonGroupCustomCell: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
            proposal: ProposedViewSize(width: bounds.width, height: nil)
        )
    }

    /// A layout keeps what its view says about its alignment to itself. The group asks for it, which is how
    /// a button of the caller's has Compose's `Modifier.align`.
    func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout ()
    ) -> CGFloat? {
        let view = subviews.first?.dimensions(in: ProposedViewSize(width: bounds.width, height: nil))
        return view.flatMap { $0[explicit: guide] }.map { bounds.minY + $0 }
    }
}

/// Hides a view that has been given no width. The group's layout leaves out what does not fit, and no
/// state has to follow it for that to show.
struct ExpressiveButtonGroupMask: Shape {
    func path(in rect: CGRect) -> Path {
        // Far enough out to leave a shadow alone.
        rect.width > 0 ? Path(rect.insetBy(dx: -100, dy: -100)) : Path()
    }
}
