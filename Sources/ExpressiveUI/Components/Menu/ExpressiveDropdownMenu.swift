import SwiftUI

/// Material's baseline dropdown menu: one card, with rows that run from edge to edge of it. Compose's
/// `DropdownMenu`, and what is behind the three dots of most Android apps.
///
/// ```swift
/// ExpressiveDropdownMenu(items: [
///     .init("Edit", systemImage: "pencil") { edit() },
///     .init("Settings", systemImage: "gearshape") { openSettings() },
///     .divider,
///     .init("Send feedback", systemImage: "envelope", trailingText: "F11") { sendFeedback() }
/// ])
/// ```
///
/// Checkable and selectable items are the same chips here as in an ``ExpressiveMenu``, in the colour
/// of its groups, since that is what Compose draws for them wherever they are put.
///
/// To open it from a button, see
/// ``SwiftUI/View/expressiveDropdownMenu(isPresented:offset:elevation:colors:shape:borderColor:borderWidth:width:initialItem:items:)``.
public struct ExpressiveDropdownMenu: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMenuWidth) private var fieldWidth
    @State private var submenus = ExpressiveSubmenus()

    /// `DropdownMenuVerticalPadding`. It stays put when the items scroll.
    private let verticalPadding: CGFloat = 8

    private let items: [ExpressiveMenuItem]
    private let elevation: ExpressiveElevation
    private let colors: ExpressiveMenuColors
    private let shape: ExpressiveCornerShape?
    private let borderColor: Color?
    private let borderWidth: CGFloat
    private let width: CGFloat?
    private let initialItem: Int?

    /// - Parameters:
    ///   - elevation: `MenuTokens.ContainerElevation`, level 2.
    ///   - shape: Nil is `MenuTokens.ContainerShape`, 4 all round.
    ///   - width: Nil is as wide as the widest item, within limits, or as the text field the menu
    ///     opens from.
    ///   - initialItem: The item to have in view when the menu opens, if there are too many to show
    ///     at once. The one that is chosen, usually.
    public init(
        items: [ExpressiveMenuItem],
        elevation: ExpressiveElevation = .level2,
        colors: ExpressiveMenuColors = .standard,
        shape: ExpressiveCornerShape? = nil,
        borderColor: Color? = nil,
        borderWidth: CGFloat = 1,
        width: CGFloat? = nil,
        initialItem: Int? = nil
    ) {
        self.items = items
        self.elevation = elevation
        self.colors = colors
        self.shape = shape
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.width = width
        self.initialItem = initialItem
    }

    public var body: some View {
        ExpressiveMenuScroll(
            reserved: verticalPadding * 2, initialItem: initialItem, onScroll: { submenus.close() }
        ) {
            ExpressiveMenuColumn(width: width ?? fieldWidth) {
                ExpressiveMenuItems(
                    items: items, palette: colors.onCard(in: scheme), elevation: elevation,
                    drawsActionsAsChips: false, submenus: $submenus
                )
            }
        }
        .padding(.vertical, verticalPadding)
        .modifier(
            ExpressiveMenuSurface(
                shape: shape ?? ExpressiveCornerShape(corners.extraSmall),
                container: colors.container(in: scheme, baseline: scheme.surfaceContainer),
                elevation: elevation,
                borderColor: borderColor,
                borderWidth: borderWidth
            )
        )
    }
}
