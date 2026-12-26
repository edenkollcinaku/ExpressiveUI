import SwiftUI

/// Where one tab is in its row, measured from the leading edge. Compose's `TabPosition`.
public struct ExpressiveTabPosition: Equatable, Sendable {
    /// The tab's leading edge.
    public var leading: CGFloat
    public var width: CGFloat
    /// How wide the tab's text and icon want to be, less the 16pt either side, and never under 24.
    public var contentWidth: CGFloat

    /// The tab's trailing edge.
    public var trailing: CGFloat { leading + width }

    public init(leading: CGFloat, width: CGFloat, contentWidth: CGFloat) {
        self.leading = leading
        self.width = width
        self.contentWidth = contentWidth
    }
}

/// What an indicator needs to know to draw itself. Compose's `TabIndicatorScope`.
///
/// Most indicators need no more than
/// ``SwiftUI/View/expressiveTabIndicatorOffset(_:matchesContentWidth:)``. One that moves some other
/// way, with a spring for each edge or along with a page being dragged, works its place out from
/// `positions`.
public struct ExpressiveTabIndicatorContext: Equatable, Sendable {
    /// Every tab, in order.
    public let positions: [ExpressiveTabPosition]
    /// The selected tab's index in `positions`.
    public let selectedIndex: Int

    /// The selected tab.
    public var selected: ExpressiveTabPosition { positions[selectedIndex] }
}

/// The primary row's indicator: 3pt tall, with round ends. `TabRowDefaults.PrimaryIndicator`.
public struct ExpressivePrimaryTabIndicator: View {
    @Environment(\.expressiveColors) private var theme

    private let width: CGFloat?
    private let height: CGFloat
    private let color: Color?
    private let corner: ExpressiveCorner

    /// - Parameters:
    ///   - width: Nil is as wide as it is told to be, which in a row is the tab's content.
    ///   - height: `ActiveIndicatorHeight`.
    ///   - color: `primary` when nil.
    ///   - corner: `ActiveIndicatorShape`, which at this height is as round as it can be.
    public init(width: CGFloat? = nil, height: CGFloat = 3, color: Color? = nil, corner: ExpressiveCorner = 3) {
        self.width = width
        self.height = height
        self.color = color
        self.corner = corner
    }

    public var body: some View {
        ExpressiveCornerShape(corner)
            .fill(color ?? theme.primary)
            .frame(width: width, height: height)
            .accessibilityHidden(true)
    }
}

/// The secondary row's indicator: 3pt tall and square. `TabRowDefaults.SecondaryIndicator`.
public struct ExpressiveSecondaryTabIndicator: View {
    @Environment(\.expressiveColors) private var theme

    private let height: CGFloat
    private let color: Color?

    /// - Parameters:
    ///   - height: `ActiveIndicatorHeight`.
    ///   - color: `primary` when nil.
    public init(height: CGFloat = 3, color: Color? = nil) {
        self.height = height
        self.color = color
    }

    public var body: some View {
        Rectangle()
            .fill(color ?? theme.primary)
            .frame(height: height)
            .accessibilityHidden(true)
    }
}

public extension View {
    /// Puts an indicator at the foot of the selected tab and moves it there when the selection
    /// changes, on the motion scheme's default spatial spring. Compose's `tabIndicatorOffset`.
    ///
    /// - Parameters:
    ///   - context: What the row passed to the indicator.
    ///   - matchesContentWidth: Whether the indicator is as wide as the tab's content rather than
    ///     the tab.
    func expressiveTabIndicatorOffset(
        _ context: ExpressiveTabIndicatorContext, matchesContentWidth: Bool = false
    ) -> some View {
        modifier(TabIndicatorOffset(context: context, matchesContentWidth: matchesContentWidth))
    }
}

private struct TabIndicatorOffset: ViewModifier {
    @Environment(\.expressiveMotion) private var motion

    let context: ExpressiveTabIndicatorContext
    let matchesContentWidth: Bool

    func body(content: Content) -> some View {
        let tab = context.selected
        let place = ExpressiveTabIndicatorLayout(
            leading: tab.leading,
            width: matchesContentWidth ? tab.contentWidth : tab.width,
            tabWidth: tab.width
        )
        place {
            // The layout moves its child on every frame of the spring. A second animation on the
            // child would trail behind the first.
            content.transaction { $0.animation = nil }
        }
        .animation(motion.defaultSpatial, value: place.animatableData)
    }
}

/// Finds out where the tabs are and which is selected, and draws the indicator over them.
struct TabIndicatorOverlay<Indicator: View>: ViewModifier {
    @Environment(\.layoutDirection) private var layoutDirection

    /// Whether the row scrolls to the selected tab.
    let scrolls: Bool
    let isSelected: (AnyHashable) -> Bool
    @ViewBuilder let indicator: (ExpressiveTabIndicatorContext) -> Indicator

    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(ExpressiveTabPlacesKey.self) { places in
                GeometryReader { proxy in
                    if let selectedIndex = places.firstIndex(where: { isSelected($0.value) }) {
                        let context = ExpressiveTabIndicatorContext(
                            positions: places.map { $0.position(in: proxy, layoutDirection) },
                            selectedIndex: selectedIndex
                        )
                        indicator(context)
                            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottomLeading)
                        if scrolls {
                            ExpressiveTabScroller(
                                stop: .init(index: selectedIndex, centre: context.selected.leading + context.selected.width / 2)
                            )
                            .accessibilityHidden(true)
                        }
                    }
                }
                .allowsHitTesting(false)
            }
            // A row inside another row's tab keeps its tabs to itself.
            .transformPreference(ExpressiveTabPlacesKey.self) { $0 = [] }
    }
}

/// One tab's report of itself.
struct ExpressiveTabPlace {
    let value: AnyHashable
    /// As wide as the tab's content, in the middle of the tab.
    let content: Anchor<CGRect>
    let tab: Anchor<CGRect>

    func position(in proxy: GeometryProxy, _ layoutDirection: LayoutDirection) -> ExpressiveTabPosition {
        // Rectangles are measured from the left in every script.
        let leading = layoutDirection == .rightToLeft ? proxy.size.width - proxy[tab].maxX : proxy[tab].minX
        // An anchor is resolved through the window, and in a row that is scrolling its last digits
        // change from frame to frame. Left in, they would start the indicator's spring over.
        func settled(_ length: CGFloat) -> CGFloat { (length * 100).rounded() / 100 }
        return ExpressiveTabPosition(
            leading: settled(leading),
            width: settled(proxy[tab].width),
            contentWidth: settled(proxy[content].width)
        )
    }
}

struct ExpressiveTabPlacesKey: PreferenceKey {
    static let defaultValue: [ExpressiveTabPlace] = []

    static func reduce(value: inout [ExpressiveTabPlace], nextValue: () -> [ExpressiveTabPlace]) {
        value += nextValue()
    }
}
