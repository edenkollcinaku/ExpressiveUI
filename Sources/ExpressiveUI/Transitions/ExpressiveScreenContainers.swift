import SwiftUI

/// Shows one of several unrelated screens, and fades through from one to the next whenever `value`
/// changes: what is under a navigation bar, a rail or a drawer.
///
/// ```swift
/// ExpressiveFadeThrough(value: destination) { destination in
///     switch destination {
///     case .home: HomePage()
///     case .library: LibraryPage()
///     }
/// }
/// ```
///
/// Material's top level transition, Android's `MaterialFadeThrough`. It is
/// ``SwiftUI/AnyTransition/expressiveFadeThrough`` with the container it needs around it.
public struct ExpressiveFadeThrough<Value: Hashable, Content: View>: View {
    private let value: Value
    private let alignment: Alignment
    private let content: (Value) -> Content

    /// - Parameter alignment: Where a screen smaller than the other one sits while both are there.
    public init(
        value: Value, alignment: Alignment = .center,
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        self.value = value
        self.alignment = alignment
        self.content = content
    }

    public var body: some View {
        ZStack(alignment: alignment) {
            content(value).id(value).transition(.expressiveFadeThrough)
        }
    }
}

/// Shows one step of several, and slides and fades to the next or back to the one before whenever
/// `value` changes: the pages of a form, the levels of a menu.
///
/// ```swift
/// ExpressiveSharedAxis(value: step) { step in
///     StepPage(step)
/// }
/// ```
///
/// Material's forward and backward transition, Android's `MaterialSharedAxis`. A larger value is
/// further forward; where the values have no such order, say which way with `direction`.
public struct ExpressiveSharedAxis<Value: Hashable, Content: View>: View {
    private let value: Value
    private let axis: ExpressiveTransitionAxis
    private let alignment: Alignment
    private let direction: (ExpressiveStepOrder<Value>) -> ExpressiveTransitionDirection
    private let content: (Value) -> Content

    @State private var order = ExpressiveStepOrder<Value>()

    /// - Parameters:
    ///   - direction: Which way the step to `value` goes.
    ///   - alignment: Where a screen smaller than the other one sits while both are there.
    public init(
        value: Value, direction: ExpressiveTransitionDirection, axis: ExpressiveTransitionAxis = .horizontal,
        alignment: Alignment = .center, @ViewBuilder content: @escaping (Value) -> Content
    ) {
        self.value = value
        self.axis = axis
        self.alignment = alignment
        self.direction = { _ in direction }
        self.content = content
    }

    /// Works the direction out for itself: a value larger than the last is a step forward.
    public init(
        value: Value, axis: ExpressiveTransitionAxis = .horizontal,
        alignment: Alignment = .center, @ViewBuilder content: @escaping (Value) -> Content
    ) where Value: Comparable {
        self.value = value
        self.axis = axis
        self.alignment = alignment
        self.direction = { $0.direction(to: value) }
        self.content = content
    }

    public var body: some View {
        ZStack(alignment: alignment) {
            content(value).id(value).transition(.expressiveSharedAxis(axis))
        }
        .expressiveTransitionDirection(direction(order))
    }
}

/// Remembers the last step, to tell a step forward from a step back.
///
/// A class, because the answer is wanted in the very update the step changes in. State set from
/// `onChange` comes one update later, when the screens have already set off.
final class ExpressiveStepOrder<Value> {
    private var last: Value?
    private var direction = ExpressiveTransitionDirection.forward

    func direction(to value: Value) -> ExpressiveTransitionDirection where Value: Comparable {
        if let last, last != value { direction = value > last ? .forward : .backward }
        last = value
        return direction
    }
}
