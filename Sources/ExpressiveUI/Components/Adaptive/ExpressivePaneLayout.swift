import SwiftUI

// What fits, which panes that is, and where they go. The rules are those of Compose's
// `PaneScaffoldDirective`, `ThreePaneScaffoldValue` and `PaneExpansionState`, written anew from a
// description of them. Copyright The Android Open Source Project, Apache License 2.0.

/// One of the three panes of a scaffold. Compose's `ThreePaneScaffoldRole`.
///
/// When there is no room for all of them, the primary pane is the last to go. Each scaffold has names
/// of its own for the three: ``list``, ``detail`` and ``extra``, or ``main``, ``supporting`` and
/// ``extra``.
public enum ExpressivePaneRole: String, CaseIterable, Codable, Sendable {
    // In the order of their priority.
    case primary, secondary, tertiary

    /// What a list-detail scaffold's list is.
    public static let list = secondary
    /// What the thing picked from the list is.
    public static let detail = primary
    /// What a supporting-pane scaffold is about.
    public static let main = primary
    /// What goes with it.
    public static let supporting = secondary
    /// The third pane of either.
    public static let extra = tertiary
}

/// How a window is divided into panes. Compose's `PaneScaffoldDirective`.
public struct ExpressivePaneDirective: Equatable, Sendable {
    /// How many panes there is room for side by side.
    public var columns: Int
    /// How many there is room for one above the other.
    public var rows: Int
    /// Between two panes side by side.
    public var columnSpacing: CGFloat
    /// Between two panes one above the other.
    public var rowSpacing: CGFloat
    /// How wide a pane is that has not asked for a width of its own.
    public var paneWidth: CGFloat
    /// How high a pane is that has gone under another one.
    public var paneHeight: CGFloat

    public init(
        columns: Int, rows: Int = 1, columnSpacing: CGFloat = 24, rowSpacing: CGFloat = 24,
        paneWidth: CGFloat = 360, paneHeight: CGFloat = 420
    ) {
        self.columns = columns
        self.rows = rows
        self.columnSpacing = columnSpacing
        self.rowSpacing = rowSpacing
        self.paneWidth = paneWidth
        self.paneHeight = paneHeight
    }

    /// One column up to 840pt, two up to 1200, and then three. Compose's
    /// `calculatePaneScaffoldDirective`, and what the scaffolds go by.
    public static func standard(for window: ExpressiveWindowSizeClass) -> Self {
        make(for: window, columns: window.width >= .large ? 3 : window.width == .expanded ? 2 : 1)
    }

    /// Two columns from 600pt on, for an app whose panes are of use at that width. Compose's
    /// `calculatePaneScaffoldDirectiveWithTwoPanesOnMediumWidth`.
    public static func dense(for window: ExpressiveWindowSizeClass) -> Self {
        make(for: window, columns: window.width >= .large ? 3 : window.width >= .medium ? 2 : 1)
    }

    /// With nothing for a length that is none, which SwiftUI would stop the app for.
    var usable: Self {
        Self(
            columns: columns, rows: rows, columnSpacing: columnSpacing.usable, rowSpacing: rowSpacing.usable,
            paneWidth: paneWidth.usable, paneHeight: paneHeight.usable
        )
    }

    private static func make(for window: ExpressiveWindowSizeClass, columns: Int) -> Self {
        let rows = columns == 1 && window.height == .expanded ? 2 : 1
        return Self(
            columns: columns, rows: rows, columnSpacing: columns > 1 ? 24 : 0, rowSpacing: rows > 1 ? 24 : 0,
            paneWidth: window.width >= .large ? 412 : 360
        )
    }
}

private extension CGFloat {
    var usable: CGFloat { isFinite ? Swift.max(self, 0) : 0 }
}

/// The room a pane would like to have. Compose's `preferredWidth` and `preferredHeight`.
public struct ExpressivePaneSize: Equatable, Sendable {
    public enum Length: Equatable, Sendable {
        case points(CGFloat)
        /// A share of the scaffold, from 0 to 1.
        case fraction(CGFloat)

        func value(in whole: CGFloat) -> CGFloat {
            let length: CGFloat
            switch self {
            case let .points(points): length = points
            case let .fraction(fraction): length = fraction * whole
            }
            return length.usable
        }
    }

    /// Beside another pane. Nil is the directive's width.
    public var width: Length?
    /// Under another pane. Nil is the directive's height.
    public var height: Length?

    public init(width: Length? = nil, height: Length? = nil) {
        self.width = width
        self.height = height
    }
}

/// Where the line between two panes is. It runs down the middle of the gap. Compose's
/// `PaneExpansionAnchor`.
public enum ExpressivePaneSplit: Hashable, Sendable {
    /// This far across the scaffold, from 0 to 1. At either end one of the panes is gone.
    case fraction(CGFloat)
    /// This far from the leading edge.
    case fromStart(CGFloat)
    /// This far from the trailing edge.
    case fromEnd(CGFloat)
    /// Where it leaves the first pane this wide.
    case firstPane(CGFloat)

    func position(in width: CGFloat, spacing: CGFloat) -> CGFloat {
        let position: CGFloat
        switch self {
        case let .fraction(fraction): position = fraction * width
        case let .fromStart(distance): position = distance
        case let .fromEnd(distance): position = width - distance
        case let .firstPane(pane): position = pane > 0 ? pane + spacing / 2 : 0
        }
        return position.isFinite ? min(max(position, 0), max(width, 0)) : width / 2
    }
}

/// What there is to show, and the rules for what to show of it.
struct ExpressivePaneRules: Equatable {
    /// The panes there are, from the leading side to the trailing one.
    var order: [ExpressivePaneRole]
    var directive: ExpressivePaneDirective
    /// The panes that go under another one rather than away, and which one that is.
    var reflow: [ExpressivePaneRole: ExpressivePaneRole] = [:]
}

/// Which panes are on the screen. Compose's `ThreePaneScaffoldValue`.
struct ExpressivePaneArrangement: Equatable {
    /// Side by side, from the leading side to the trailing one.
    private(set) var columns: [ExpressivePaneRole] = []
    /// Under the only column.
    private(set) var reflowed: ExpressivePaneRole?

    /// - Parameter history: The panes that have been gone to, the last one last. The latest have the first
    ///   claim on the room, and what they leave goes to the others by priority.
    init(_ history: some BidirectionalCollection<ExpressivePaneRole>, by rules: ExpressivePaneRules) {
        let room = min(max(rules.directive.columns, 1), rules.order.count)
        var shown: [ExpressivePaneRole] = []
        for pane in history.reversed() {
            guard shown.count < room else { break }
            if rules.order.contains(pane), !shown.contains(pane) { shown.append(pane) }
        }
        for pane in ExpressivePaneRole.allCases where shown.count < room {
            if rules.order.contains(pane), !shown.contains(pane) { shown.append(pane) }
        }
        columns = rules.order.filter(shown.contains)

        guard rules.directive.columns <= 1, rules.directive.rows > 1 else { return }
        reflowed = ExpressivePaneRole.allCases.first { pane in
            guard rules.order.contains(pane), !shown.contains(pane), let anchor = rules.reflow[pane] else { return false }
            return shown.contains(anchor)
        }
    }

    func shows(_ pane: ExpressivePaneRole) -> Bool { columns.contains(pane) || reflowed == pane }

    /// The panes on either side of the line that can be dragged. There is one with exactly two.
    var pair: [ExpressivePaneRole]? { columns.count == 2 ? columns : nil }
}

/// Where the panes are in a scaffold of a certain size, measured from its leading edge.
struct ExpressivePaneFrames: Equatable {
    /// A pane that has been squeezed out by the line is not among them.
    private(set) var frames: [ExpressivePaneRole: CGRect] = [:]
    /// Where the line between two panes is.
    private(set) var line: CGFloat?

    /// - Parameter line: Where the line has been put, or nil for the panes' own widths.
    init(
        _ arrangement: ExpressivePaneArrangement, in size: CGSize, directive: ExpressivePaneDirective,
        sizes: [ExpressivePaneRole: ExpressivePaneSize] = [:], line: CGFloat? = nil
    ) {
        if let reflowed = arrangement.reflowed, let upper = arrangement.columns.first {
            let wanted = sizes[reflowed]?.height?.value(in: size.height) ?? directive.paneHeight
            // The upper one has at least half.
            let height = min(max(size.height - directive.rowSpacing - wanted, size.height / 2), size.height)
            let top = height + directive.rowSpacing
            frames[upper] = CGRect(x: 0, y: 0, width: size.width, height: height)
            frames[reflowed] = CGRect(x: 0, y: top, width: size.width, height: max(size.height - top, 0))
            return
        }
        if let pair = arrangement.pair, let line {
            self.line = line
            split(pair, at: line, in: size, spacing: directive.columnSpacing)
            return
        }

        let panes = arrangement.columns
        let spacing = directive.columnSpacing
        let room = max(size.width - spacing * CGFloat(panes.count - 1), 0)
        var widths = panes.map { sizes[$0]?.width?.value(in: size.width) ?? directive.paneWidth }
        let wanted = widths.reduce(0, +)
        if wanted > room {
            widths = widths.map { $0 * room / wanted }
        } else if let first = ExpressivePaneRole.allCases.compactMap(panes.firstIndex(of:)).first {
            widths[first] += room - wanted
        }
        var x: CGFloat = 0
        for (pane, width) in zip(panes, widths) {
            frames[pane] = CGRect(x: x, y: 0, width: width, height: size.height)
            x += width + spacing
        }
        if arrangement.pair != nil { self.line = widths[0] + spacing / 2 }
    }

    /// Each pane keeps half of the gap away from the line, until the line is that close to the edge.
    /// From there on the pane on that side is gone, and the other one gets its half back.
    private mutating func split(_ pair: [ExpressivePaneRole], at line: CGFloat, in size: CGSize, spacing: CGFloat) {
        let half = spacing / 2
        let start = line < half ? 2 * line : line + half
        let end = size.width - line < half ? 2 * line - size.width : line - half
        if line > half { frames[pair[0]] = CGRect(x: 0, y: 0, width: end, height: size.height) }
        if size.width - line > half {
            frames[pair[1]] = CGRect(x: start, y: 0, width: size.width - start, height: size.height)
        }
    }
}
