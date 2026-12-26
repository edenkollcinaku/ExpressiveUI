import SwiftUI

/// Material 3's segmented dropdown menu: groups of items, each group a card, each item a chip
/// inside it, with the corners of both runs rounding at the ends and squaring in the middle.
///
/// ```swift
/// ExpressiveMenu(groups: [
///     .init("Modification", items: [
///         .init("Edit", systemImage: "pencil", supportingText: "Edit mode", isOn: $editing),
///         .init("Settings", systemImage: "gearshape") { openSettings() }
///     ]),
///     .init("Navigation", items: [
///         .init("Home", systemImage: "house") { goHome() }
///     ])
/// ])
/// ```
///
/// This is the menu's surface and contents, for a page of your own. To open it from a button, see
/// ``SwiftUI/View/expressiveMenu(isPresented:anchorPosition:offset:elevation:colors:width:groups:)``. The
/// menu Android apps have had all along, one card with rows from edge to edge, is
/// ``ExpressiveDropdownMenu``.
public struct ExpressiveMenu: View {
    @Environment(\.expressiveMenuWidth) private var fieldWidth
    @State private var submenus = ExpressiveSubmenus()

    private let groups: [ExpressiveMenuGroup]
    private let elevation: ExpressiveElevation
    private let colors: ExpressiveMenuColors
    private let width: CGFloat?

    /// - Parameters:
    ///   - elevation: How far each group floats. `MenuTokens.ContainerElevation`, level 2, which is
    ///     what separates the menu from the page.
    ///   - colors: `.standard`, `.vibrant`, or either with some of its colours changed.
    ///   - width: Nil is as wide as the widest item, within limits.
    public init(
        groups: [ExpressiveMenuGroup],
        elevation: ExpressiveElevation = .level2,
        colors: ExpressiveMenuColors = .standard,
        width: CGFloat? = nil
    ) {
        self.groups = groups
        self.elevation = elevation
        self.colors = colors
        self.width = width
    }

    // The menu itself paints nothing. `DropdownMenuPopup` is a positioned column and each group is
    // its own surface, which is the whole point of a *segmented* menu: the gaps are gaps, and
    // whatever is behind the menu shows through them.
    public var body: some View {
        ExpressiveMenuScroll(shadowRoom: 8, onScroll: { submenus.close() }) {
            // `MenuDefaults.GroupSpacing`.
            ExpressiveMenuColumn(width: width ?? fieldWidth, spacing: 2) {
                ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                    GroupView(
                        group: group, index: index, count: groups.count,
                        palette: group.colors ?? colors,
                        elevation: group.elevation ?? elevation,
                        submenus: $submenus
                    )
                }
            }
            // The labels and the gaps are the menu too: pressing one closes a submenu and no more.
            .background(
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { submenus.close() }
                    .accessibilityHidden(true)
            )
        }
    }

    private struct GroupView: View {
        @Environment(\.expressiveColors) private var colors
        @Environment(\.expressiveCorners) private var corners
        @Environment(\.expressiveMotion) private var motion

        let group: ExpressiveMenuGroup
        let index: Int
        let count: Int
        let palette: ExpressiveMenuColors
        let elevation: ExpressiveElevation
        @Binding var submenus: ExpressiveSubmenus

        /// Whether a pointer has been here and gone. A group nobody has pointed at keeps the corners
        /// its place gives it.
        @State private var isInactive = false

        private var shape: ExpressiveCornerShape {
            isInactive
                ? group.inactiveShape ?? ExpressiveMenuShapes.inactiveGroup(in: corners)
                : group.shape ?? ExpressiveMenuShapes.group(index: index, count: count, in: corners)
        }

        var body: some View {
            ExpressiveMenuColumn(fills: true) {
                label
                ExpressiveMenuItems(
                    items: group.items, palette: palette, elevation: elevation, group: index,
                    drawsActionsAsChips: true, submenus: $submenus
                )
            }
            // `DropdownMenuGroupVerticalPadding`.
            .padding(group.contentPadding ?? EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
            .modifier(
                ExpressiveMenuSurface(
                    shape: shape,
                    // `StandardMenuTokens.ContainerColor`.
                    container: palette.container(in: colors, baseline: colors.surfaceContainerLow),
                    elevation: elevation,
                    borderColor: group.borderColor,
                    borderWidth: group.borderWidth
                )
            )
            .animation(motion.fastSpatial, value: isInactive)
            .onHover { isInactive = !$0 }
        }

        @ViewBuilder private var label: some View {
            if group.label != nil || group.labelView != nil {
                ExpressiveMenuPreferredWidth {
                    Group {
                        if let labelView = group.labelView {
                            labelView.expressiveFont(\.labelLarge)
                        } else if let label = group.label {
                            Text(label).expressiveTextStyle(\.labelLarge)
                        }
                    }
                    .foregroundStyle(palette.content(in: colors))
                    // `DropdownMenuGroupLabelHorizontalPadding`.
                    .padding(EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 4))
                    // `DropdownMenuGroupDefaultMinHeight`.
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                }
                if group.showsDivider { ExpressiveMenuDivider(isInset: true) }
            }
        }
    }
}

/// The surface behind a group, and behind a whole ``ExpressiveDropdownMenu``.
struct ExpressiveMenuSurface: ViewModifier {
    let shape: ExpressiveCornerShape
    let container: Color
    let elevation: ExpressiveElevation
    let borderColor: Color?
    let borderWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .clipShape(shape)
            .background { shape.fill(container).expressiveElevation(elevation) }
            .overlay {
                if let borderColor {
                    shape.strokeBorder(borderColor, lineWidth: borderWidth).allowsHitTesting(false)
                }
            }
    }
}
