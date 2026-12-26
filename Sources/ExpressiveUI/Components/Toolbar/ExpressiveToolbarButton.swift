import SwiftUI

/// The icon button of a toolbar. Compose's `IconButton` and `IconToggleButton`, as a toolbar has them.
///
/// The toolbars build these from their `items`. Between views of your own, use it directly:
///
/// ```swift
/// ExpressiveFloatingToolbar {
///     ExpressiveToolbarButton(systemImage: "bold", label: "Bold", isSelected: isBold) { isBold.toggle() }
///     Divider().frame(height: 24)
///     ExpressiveToolbarButton(systemImage: "textformat", label: "Format") { showFormat() }
/// }
/// ```
///
/// It is 40 across with an icon of 24, and takes up 48. It has no container unless you ask for a
/// `variant` that does, and follows the toolbar's content colour. Its corners stay round when it is
/// pressed: for the one that squares up, put a `Button` with `.buttonStyle(.expressiveIcon)` in the
/// toolbar instead.
public struct ExpressiveToolbarButton: View {
    @Environment(\.expressiveMinimumInteractiveSize) private var minimum
    @Environment(\.expressiveToolbarAxis) private var axis

    private let item: ExpressiveToolbarItem

    /// - Parameters:
    ///   - label: What the tooltip says and VoiceOver reads.
    ///   - isSelected: Whether it is on, for a button that can be. Nil is one that just does something.
    ///   - variant: How much weight it carries. `.filled` for the one main action.
    ///   - length: How long the container is along the toolbar, if not 40. Material's samples give the
    ///     main action 64 in a floating toolbar and 56 in a docked one.
    public init(
        systemImage: String,
        label: LocalizedStringKey,
        isSelected: Bool? = nil,
        variant: ExpressiveIconButtonStyle.Variant = .standard,
        length: CGFloat? = nil,
        action: @escaping () -> Void
    ) {
        self.init(
            item: ExpressiveToolbarItem(
                systemImage: systemImage, label: label, isSelected: isSelected,
                variant: variant, length: length, action: action
            )
        )
    }

    /// Draws an item. Its ``ExpressiveToolbarItem/labelContent(_:)`` and
    /// ``ExpressiveToolbarItem/iconContent(_:)`` take text that is not a localised key and an icon that
    /// is not a symbol.
    public init(item: ExpressiveToolbarItem) {
        self.item = item
    }

    public var body: some View {
        if let custom = item.custom {
            custom.view
        } else {
            press
                .disabled(!item.isEnabled)
                .expressiveTooltip(item.name)
                .layoutValue(key: ExpressiveInteractiveInset.self, value: item.inset(in: minimum, along: axis))
        }
    }

    @ViewBuilder private var press: some View {
        if let isOn = item.selection {
            Toggle(isOn: Binding(get: { isOn }, set: { _ in withTransaction(Transaction(animation: nil), item.action) })) {
                label
            }
            .toggleStyle(Style(variant: item.variant, size: item.size(along: axis)))
        } else {
            Button(changingLabel: item.action) { label }
                .buttonStyle(
                    ExpressivePressStyle { label, isPressed in
                        Container(
                            label: label, variant: item.variant, size: item.size(along: axis),
                            isOn: nil, isPressed: isPressed
                        )
                    }
                )
        }
    }

    private var label: some View {
        Label {
            item.name
        } icon: {
            item.icon
        }
    }

    private struct Style: ToggleStyle {
        let variant: ExpressiveIconButtonStyle.Variant
        let size: CGSize

        func makeBody(configuration: Configuration) -> some View {
            ExpressiveTogglePress(configuration: configuration) { label, isPressed in
                Container(label: label, variant: variant, size: size, isOn: configuration.isOn, isPressed: isPressed)
            }
        }
    }

    private struct Container<Content: View>: View {
        @Environment(\.expressiveColors) private var theme
        @Environment(\.expressiveContentColor) private var surrounding
        @Environment(\.isEnabled) private var isEnabled

        let label: Content
        let variant: ExpressiveIconButtonStyle.Variant
        let size: CGSize
        /// Nil for an action.
        let isOn: Bool?
        let isPressed: Bool

        var body: some View {
            label
                .labelStyle(.iconOnly)
                .expressiveIconSize(ExpressiveToolbarMetrics.iconSize)
                .frame(width: size.width, height: size.height)
                .modifier(
                    ExpressiveButtonContainer(
                        // `IconButtonDefaults.standardShape` and its siblings.
                        shape: ExpressiveCornerShape(.full),
                        palette: palette,
                        borderWidth: 1,
                        isPressed: isPressed,
                        isOn: isOn ?? false,
                        morph: \.defaultEffects
                    )
                )
        }

        private var palette: ExpressiveButtonPalette {
            guard let isOn else {
                return variant.palette(in: theme, surrounding: surrounding, isEnabled: isEnabled)
            }
            // `IconButtonDefaults.iconToggleButtonColors()`: an `IconToggleButton` that is off follows its
            // surroundings, like an `IconButton`. The ones that change shape do not.
            let colors = ExpressiveToggleButtonColors(content: variant == .standard ? surrounding : nil)
            return variant.togglePalette(
                in: theme, surrounding: surrounding, isEnabled: isEnabled, isOn: isOn, overriding: colors
            )
        }
    }
}
