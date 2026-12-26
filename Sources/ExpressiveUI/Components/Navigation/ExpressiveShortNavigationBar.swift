import SwiftUI

/// Material 3 Expressive's navigation bar, 64pt high. Compose's `ShortNavigationBar`.
///
/// ```swift
/// ExpressiveShortNavigationBar(selection: $tab, items: tabs)
/// ```
///
/// In a window with more width, such as a phone on its side, the icons go beside their labels and the
/// destinations move together:
///
/// ```swift
/// ExpressiveShortNavigationBar(
///     selection: $tab, items: tabs, arrangement: .centered, iconPosition: .leading
/// )
/// ```
///
/// It is placed as ``ExpressiveNavigationBar`` is, and takes the same items. Labels are always shown.
public struct ExpressiveShortNavigationBar<Content: View>: View {
    @Environment(\.expressiveColors) private var theme

    private let arrangement: ExpressiveShortNavigationBarArrangement
    private let containerColor: Color?
    private let contentColor: Color?
    private let style: ExpressiveNavigationItemStyle
    private let content: Content

    /// - Parameters:
    ///   - containerColor: `surfaceContainer` unless you say otherwise.
    ///   - contentColor: What a press is tinted with. Left out, the role that is legible on the
    ///     container.
    ///   - content: Three to six ``ExpressiveNavigationItem``s.
    public init(
        arrangement: ExpressiveShortNavigationBarArrangement = .equalWeight,
        iconPosition: ExpressiveNavigationIconPosition = .top,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        @ViewBuilder content: () -> Content
    ) {
        self.arrangement = arrangement
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.style = ExpressiveNavigationItemStyle(place: .shortBar(iconPosition), colors: itemColors)
        self.content = content()
    }

    public var body: some View {
        // `NavigationBarTokens.ContainerHeight`.
        ExpressiveNavigationRow(arrangement: arrangement, minHeight: 64, stretchesItems: true) { content }
            .expressiveNavigationTabs()
            .environment(\.expressiveNavigationItemStyle, style)
            .expressiveNavigationSurface(
                containerColor ?? theme.surfaceContainer, contentColor: contentColor, edges: [.horizontal, .bottom]
            )
    }
}

public extension ExpressiveShortNavigationBar {
    /// - Parameters:
    ///   - selection: The destination currently shown.
    ///   - items: Three to five destinations, or up to six when they are centred.
    ///   - onReselect: Runs when the current destination is tapped again, which is where an app scrolls
    ///     to the top or goes back to the first screen.
    init<Value: Hashable>(
        selection: Binding<Value>,
        items: [ExpressiveNavigationBarItem<Value>],
        arrangement: ExpressiveShortNavigationBarArrangement = .equalWeight,
        iconPosition: ExpressiveNavigationIconPosition = .top,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        onReselect: ((Value) -> Void)? = nil
    ) where Content == ExpressiveNavigationItems<Value> {
        self.init(
            arrangement: arrangement, iconPosition: iconPosition, containerColor: containerColor,
            contentColor: contentColor, itemColors: itemColors
        ) {
            ExpressiveNavigationItems(selection: selection, items: items, onReselect: onReselect)
        }
    }
}
