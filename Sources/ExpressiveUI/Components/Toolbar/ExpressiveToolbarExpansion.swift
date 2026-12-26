import SwiftUI

// Ported from `VerticalNestedScrollExpansionNode` in FloatingToolbar.kt of `androidx.compose.material3`.

public extension View {
    /// Collapses a floating toolbar when the `ScrollView`, `List` or `Form` in this view has gone some
    /// way towards its end, and expands it when it has come back as far. Compose's
    /// `Modifier.floatingToolbarVerticalNestedScroll`.
    ///
    /// ```swift
    /// ScrollView { … }
    ///     .expressiveToolbarExpansion($isExpanded)
    ///     .expressiveFloatingToolbar(alignment: .bottomTrailing) {
    ///         ExpressiveFloatingToolbar(expanded: isExpanded, fab: compose, items: actions)
    ///     }
    /// ```
    ///
    /// - Parameters:
    ///   - isExpanded: What the toolbar is given as `expanded`. It can be changed from anywhere else too:
    ///     the way to go is then counted from there.
    ///   - expandThreshold: How far back the content has to come.
    ///   - collapseThreshold: How far on it has to go.
    ///   - startsAtEnd: Turns the two round, for a chat, which opens at its end. `reverseLayout`.
    func expressiveToolbarExpansion(
        _ isExpanded: Binding<Bool>,
        expandThreshold: CGFloat = 40,
        collapseThreshold: CGFloat = 40,
        startsAtEnd: Bool = false
    ) -> some View {
        modifier(
            ExpressiveToolbarExpansion(
                isExpanded: isExpanded, expandThreshold: expandThreshold, collapseThreshold: collapseThreshold,
                startsAtEnd: startsAtEnd
            )
        )
    }
}

private struct ExpressiveToolbarExpansion: ViewModifier {
    @Binding var isExpanded: Bool
    let expandThreshold: CGFloat
    let collapseThreshold: CGFloat
    let startsAtEnd: Bool
    @StateObject private var connection = ExpressiveToolbarExpansionConnection()

    func body(content: Content) -> some View {
        connection.set = { if isExpanded != $0 { isExpanded = $0 } }
        connection.startsAtEnd = startsAtEnd
        return content
            .expressiveNestedScroll(connection)
            .onAppear(perform: update)
            .onChange(of: isExpanded) { _ in update() }
            .onChange(of: [expandThreshold, collapseThreshold]) { _ in update() }
    }

    private func update() {
        connection.update(isExpanded: isExpanded, expand: expandThreshold, collapse: collapseThreshold)
    }
}

/// Counts how far the content has gone since the toolbar last changed.
@MainActor
final class ExpressiveToolbarExpansionConnection: ObservableObject, ExpressiveScrollConnection {
    weak var scroll: ExpressiveScrollFollower?
    var set: (Bool) -> Void = { _ in }
    var startsAtEnd = false

    private var expand: CGFloat = 40
    private var collapse: CGFloat = 40
    private var contentOffset: CGFloat = 0
    /// Where the content has to get to for the toolbar to change.
    private var threshold: CGFloat = 0

    func update(isExpanded: Bool, expand: CGFloat, collapse: CGFloat) {
        self.expand = max(expand, 0)
        self.collapse = max(collapse, 0)
        threshold = isExpanded ? contentOffset - self.collapse : contentOffset + self.expand
    }

    func postScroll(consumed: CGFloat, available: CGFloat) -> CGFloat {
        let distance = startsAtEnd ? -consumed : consumed
        contentOffset += distance
        if distance < 0, contentOffset <= threshold {
            threshold = contentOffset + expand
            set(false)
        } else if distance > 0, contentOffset >= threshold {
            threshold = contentOffset - collapse
            set(true)
        }
        return 0
    }
}
