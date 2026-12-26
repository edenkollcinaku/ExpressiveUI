import SwiftUI

/// The floating action button beside a floating toolbar. Compose's
/// `FloatingToolbarDefaults.StandardFloatingActionButton` and `VibrantFloatingActionButton`.
///
/// A description and not a view, because its size is the toolbar's to say: 80 while the toolbar is
/// collapsed, and 56 beside it when it is open.
public struct ExpressiveToolbarFAB {
    public var systemImage: String
    /// What VoiceOver reads.
    public var label: LocalizedStringKey
    /// Nil is the toolbar's `fabContainer` and `fabContent`.
    public var color: ExpressiveFABColor?
    /// Nil is level 2, and level 3 under a pointer.
    public var elevation: ExpressiveStateElevation?
    /// Nil is `FloatingActionButtonDefaults.shape`, 16 all round at either size.
    public var shape: (any Shape)?
    public var action: () -> Void

    var slots = ExpressiveToolbarItem.Slots()

    public init(
        systemImage: String = "plus",
        label: LocalizedStringKey,
        color: ExpressiveFABColor? = nil,
        elevation: ExpressiveStateElevation? = nil,
        shape: (any Shape)? = nil,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.label = label
        self.color = color
        self.elevation = elevation
        self.shape = shape
        self.action = action
    }

    /// Uses `content` in place of the label, in the tooltip and read out. For text that is not a
    /// localised key.
    public func labelContent(_ content: () -> Text) -> ExpressiveToolbarFAB {
        var fab = self
        fab.slots.label = content()
        return fab
    }

    /// Draws `content` where the icon goes, in a box of 24.
    public func iconContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveToolbarFAB {
        var fab = self
        fab.slots.icon = AnyView(content())
        return fab
    }
}

/// Draws the button in whatever size it is given.
struct ExpressiveToolbarFABView: View {
    @Environment(\.expressiveCorners) private var corners

    let fab: ExpressiveToolbarFAB
    /// The toolbar's.
    let color: ExpressiveFABColor

    var body: some View {
        Button(changingLabel: fab.action) {
            Label {
                name
            } icon: {
                fab.slots.icon ?? AnyView(ExpressiveToolbarSymbol(name: fab.systemImage))
            }
        }
        .buttonStyle(
            ExpressivePressStyle { label, isPressed in
                label
                    .labelStyle(.iconOnly)
                    .expressiveIconSize(ExpressiveToolbarMetrics.iconSize)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .modifier(
                        ExpressiveFABContainer(
                            shape: fab.shape.map { ExpressiveAnyShape($0) }
                                ?? ExpressiveAnyShape(
                                    ExpressiveCornerShape(ExpressiveFABSize.baseline.corner(in: corners))
                                ),
                            color: fab.color ?? color,
                            elevation: fab.elevation ?? ExpressiveStateElevation(.level2, hovered: .level3),
                            isPressed: isPressed
                        )
                    )
            }
        )
        .expressiveTooltip(name)
    }

    private var name: Text { fab.slots.label ?? Text(fab.label) }
}
