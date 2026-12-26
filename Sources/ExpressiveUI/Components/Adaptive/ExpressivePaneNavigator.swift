import SwiftUI

/// A pane to go to, and what to show in it. Compose's `ThreePaneScaffoldDestinationItem`.
public struct ExpressivePaneDestination<Item: Hashable>: Hashable {
    public var pane: ExpressivePaneRole
    public var item: Item?

    public init(_ pane: ExpressivePaneRole, item: Item? = nil) {
        self.pane = pane
        self.item = item
    }
}

extension ExpressivePaneDestination: Sendable where Item: Sendable {}
extension ExpressivePaneDestination: Encodable where Item: Encodable {}
extension ExpressivePaneDestination: Decodable where Item: Decodable {}

/// How far back a step back goes. Compose's `BackNavigationBehavior`.
public enum ExpressivePaneBackBehavior: Sendable {
    /// One destination.
    case latest
    /// To the last one that had other panes on the screen. With the list and the detail side by side
    /// there is none, and back is the business of whatever the scaffold is in.
    case untilPanesChange
    /// To the last one in another pane.
    case untilPaneChanges
    /// To the last one with another item, or with other panes on the screen.
    case untilItemChanges
}

/// Where a pane scaffold has been and what it shows, to be read and driven from code. Compose's
/// `ThreePaneScaffoldNavigator`.
///
/// ```swift
/// @StateObject private var navigator = ExpressivePaneNavigator<Mail.ID>(startingAt: .list)
///
/// Button(mail.subject) { navigator.navigate(to: .detail, item: mail.id) }
/// ```
///
/// It keeps a history of destinations and leaves it to the scaffold how many of them there is room to
/// show, so the same history is one pane on a phone and two on a tablet. Give each scaffold one of its
/// own.
@MainActor
public final class ExpressivePaneNavigator<Item: Hashable>: ObservableObject {
    public typealias Destination = ExpressivePaneDestination<Item>

    /// Never empty. Save it to come back to it later: it is `Codable` when `Item` is.
    @Published public private(set) var history: [Destination]
    /// What ``goBack()`` does, and with it the Escape key and the swipe from the edge.
    @Published public var backBehavior: ExpressivePaneBackBehavior
    /// The rules of the scaffold this belongs to, which it hands over when it appears.
    @Published var rules: ExpressivePaneRules
    @Published private var splits: [Set<ExpressivePaneRole>: ExpressivePaneSplit] = [:]

    /// The item each pane had when it was last left.
    private var itemsLeftBehind: [ExpressivePaneRole: Item] = [:]
    let motion: ExpressivePaneMotion

    /// - Parameters:
    ///   - pane: Usually `.list` or `.main`.
    ///   - history: A ``history`` that was saved. When there is something in it, it is where to start.
    public convenience init(
        startingAt pane: ExpressivePaneRole, item: Item? = nil, restoring history: [Destination] = [],
        backBehavior: ExpressivePaneBackBehavior = .untilPanesChange
    ) {
        self.init(
            history: history.isEmpty ? [Destination(pane, item: item)] : history, backBehavior: backBehavior,
            clock: ExpressiveFrameClock()
        )
    }

    init(history: [Destination], backBehavior: ExpressivePaneBackBehavior, clock: ExpressiveFrameClock) {
        self.history = history
        self.backBehavior = backBehavior
        rules = ExpressivePaneRules(
            order: ExpressivePaneRole.allCases, directive: ExpressivePaneDirective(columns: 1, columnSpacing: 0)
        )
        motion = ExpressivePaneMotion(clock: clock)
        motion.onSplit = { [weak self] pair, split in self?.splits[Set(pair)] = split }
    }

    /// The destination that was gone to last.
    public var current: Destination { history[history.count - 1] }

    /// Whether there is room for `pane` at the moment.
    public func isShown(_ pane: ExpressivePaneRole) -> Bool { arrangement.shows(pane) }

    /// What `pane` was last sent. A pane that has been left keeps its item until it is sent another,
    /// so that it does not empty itself while it slides away.
    public func item(in pane: ExpressivePaneRole) -> Item? {
        if let last = history.last(where: { $0.pane == pane }) { return last.item }
        return isShown(pane) ? nil : itemsLeftBehind[pane]
    }

    // MARK: Going

    /// Goes to `pane`, which is then on the screen whatever else is.
    public func navigate(to pane: ExpressivePaneRole, item: Item? = nil) {
        history.append(Destination(pane, item: item))
    }

    /// Whether ``goBack()`` has anywhere to go. A page with a back button of its own shows it while
    /// this is true.
    public var canGoBack: Bool { indexBehind != nil }

    /// Goes back as far as ``backBehavior`` says, and returns false if that is nowhere.
    @discardableResult
    public func goBack() -> Bool {
        guard let index = indexBehind else { return false }
        for left in history[(index + 1)...] { itemsLeftBehind[left.pane] = left.item }
        history.removeSubrange((index + 1)...)
        return true
    }

    private var indexBehind: Int? {
        let history = history
        let current = current
        let shown = arrangement
        var there = shown
        for index in history.indices.dropLast().reversed() {
            // Going from one item to the next in a pane changes nothing about the panes, and a long
            // history is mostly that.
            if history[index].pane != history[index + 1].pane { there = arrangement(upTo: index) }
            switch backBehavior {
            case .latest: return index
            case .untilPanesChange: if there != shown { return index }
            case .untilPaneChanges: if history[index].pane != current.pane { return index }
            case .untilItemChanges: if history[index].item != current.item || there != shown { return index }
            }
        }
        return nil
    }

    var arrangement: ExpressivePaneArrangement { arrangement(upTo: history.count - 1) }

    private func arrangement(upTo index: Int) -> ExpressivePaneArrangement {
        ExpressivePaneArrangement(history[...index].lazy.map(\.pane), by: rules)
    }

    // MARK: The line between two panes

    /// Where the line between the two panes on the screen has been put or is on its way to, or nil while
    /// they have their own widths. Each pair of panes has a line of its own and finds it again where it was.
    public var split: ExpressivePaneSplit? { splits[pair] }

    /// Moves the line between the two panes, whether they are on the screen now or will be when there
    /// is room. Nil gives them their own widths back.
    public func setSplit(_ split: ExpressivePaneSplit?, animated: Bool = false) {
        // Panes that were gone to a moment ago are not on the screen yet, and have no line there to move.
        if animated, motion.arrangement == arrangement, motion.settle(to: split) { return }
        motion.dropLine()
        splits[pair] = split
    }

    /// The panes there would be with room for two.
    private var pair: Set<ExpressivePaneRole> {
        var rules = rules
        rules.directive.columns = 2
        return Set(ExpressivePaneArrangement(history.lazy.map(\.pane), by: rules).columns)
    }
}
