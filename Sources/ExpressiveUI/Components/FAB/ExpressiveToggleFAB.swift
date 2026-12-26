// The way the button turns from one state to the other is ported from Compose's
// FloatingActionButtonMenu.kt.

import SwiftUI

/// The colours of a floating action button that turns into a close button. A field left nil comes
/// from the theme. Compose's `ToggleFloatingActionButtonDefaults.containerColor` and `iconColor`.
public struct ExpressiveToggleFABColors: Equatable, Sendable {
    /// The container while off. `primaryContainer`.
    public var container: Color?
    /// The icon while off. `onPrimaryContainer`.
    public var icon: Color?
    /// The container while on. `primary`.
    public var checkedContainer: Color?
    /// The icon while on. `onPrimary`.
    public var checkedIcon: Color?

    public init(
        container: Color? = nil, icon: Color? = nil,
        checkedContainer: Color? = nil, checkedIcon: Color? = nil
    ) {
        self.container = container
        self.icon = icon
        self.checkedContainer = checkedContainer
        self.checkedIcon = checkedIcon
    }
}

/// Material 3's toggle floating action button: a FAB that turns into a round close button while
/// something it opened is showing. Compose's `ToggleFloatingActionButton`.
///
/// ```swift
/// ExpressiveToggleFAB(isOn: $isOpen, size: .medium)
///     .accessibilityLabel("Tools")
/// ```
///
/// ``ExpressiveFABMenu`` has one already. This is for opening something else, such as a panel.
///
/// Whatever size it starts at, it ends up at 56 in a corner of the space it started with, so nothing
/// around it moves. A small one is smaller than that and grows, 8pt past its space on every side.
public struct ExpressiveToggleFAB<Icon: View>: View {
    @Binding private var isOn: Bool
    private let size: ExpressiveFABSize
    private let colors: ExpressiveToggleFABColors
    private let alignment: Alignment
    private let icon: (Double) -> Icon

    /// - Parameters:
    ///   - isOn: Whether it shows as a close button.
    ///   - size: How big it is while off.
    ///   - colors: What it is painted with in either state.
    ///   - alignment: Which corner of its original space it keeps to while on.
    ///   - icon: The icon, given how far it is from off to on. That runs from 0 to 1, and a little past
    ///     1 while the spring settles, so change icons at a half.
    public init(
        isOn: Binding<Bool>,
        size: ExpressiveFABSize = .baseline,
        colors: ExpressiveToggleFABColors = ExpressiveToggleFABColors(),
        alignment: Alignment = .topTrailing,
        @ViewBuilder icon: @escaping (_ progress: Double) -> Icon
    ) {
        _isOn = isOn
        self.size = size
        self.colors = colors
        self.alignment = alignment
        self.icon = icon
    }

    public var body: some View {
        ToggleFABButton(isOn: isOn, size: size, colors: colors, alignment: alignment, icon: icon) {
            isOn.toggle()
        }
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) { icon(isOn ? 1 : 0) }
        }
    }
}

public extension ExpressiveToggleFAB where Icon == Image {
    /// The same button with two SF Symbols, which change places halfway.
    init(
        isOn: Binding<Bool>,
        systemImage: String = "plus",
        checkedSystemImage: String = "xmark",
        size: ExpressiveFABSize = .baseline,
        colors: ExpressiveToggleFABColors = ExpressiveToggleFABColors(),
        alignment: Alignment = .topTrailing
    ) {
        self.init(isOn: isOn, size: size, colors: colors, alignment: alignment) { progress in
            Image(systemName: progress > 0.5 ? checkedSystemImage : systemImage)
        }
    }
}

/// What a toggle FAB measures on its way from a FAB to a close button. `ToggleFloatingActionButton`
/// interpolates all of these by the same progress, and lets a spring carry them past the end.
struct ExpressiveToggleFABGeometry: Equatable {
    /// `FabMenuBaselineTokens.CloseButtonContainerHeight` and `CloseButtonIconSize`.
    static let checkedContainer: CGFloat = 56
    static let checkedIcon: CGFloat = 20

    var container: CGFloat
    var corner: CGFloat
    var icon: CGFloat

    /// How far the close button stands out of the space it keeps, on every side. Only a small one is
    /// smaller than that to begin with, and Compose centres what does not fit.
    static func overhang(for size: ExpressiveFABSize) -> CGFloat {
        max((checkedContainer - size.container) / 2, 0)
    }

    init(size: ExpressiveFABSize, progress: CGFloat) {
        container = lerp(size.container, Self.checkedContainer, progress)
        // Numbers in Compose rather than roles, so that an app's own corner scale leaves them be.
        corner = lerp(size.corner(in: ExpressiveCornerScale()).points, Self.checkedContainer / 2, progress)
        icon = lerp(size.icon, Self.checkedIcon, progress)
    }
}

/// The button itself, which leaves it to its owner what it is called and what it does.
struct ToggleFABButton<Icon: View>: View {
    @Environment(\.expressiveMotion) private var motion

    let isOn: Bool
    let size: ExpressiveFABSize
    let colors: ExpressiveToggleFABColors
    let alignment: Alignment
    @ViewBuilder let icon: (Double) -> Icon
    let action: () -> Void

    var body: some View {
        Button(changingLabel: action) {
            // The style draws all of it. An empty label would leave nothing for the press to land on.
            Color.clear
        }
        .buttonStyle(
            ExpressivePressStyle { _, isPressed in
                ExpressiveAnimatedNumber(value: isOn ? 1 : 0, animation: motion.fastSpatial) { progress in
                    ToggleFABFace(
                        progress: progress, size: size, overrides: colors,
                        alignment: alignment, isPressed: isPressed, icon: icon
                    )
                }
            }
        )
    }
}

private struct ToggleFABFace<Icon: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveContentColor) private var contentColor
    @Environment(\.isEnabled) private var isEnabled

    let progress: CGFloat
    let size: ExpressiveFABSize
    let overrides: ExpressiveToggleFABColors
    let alignment: Alignment
    let isPressed: Bool
    let icon: (Double) -> Icon

    var body: some View {
        let geometry = ExpressiveToggleFABGeometry(size: size, progress: progress)
        let shape = ExpressiveCornerShape(.points(geometry.corner))
        icon(progress)
            .foregroundStyle(isTurned ? checkedIconColor : iconColor)
            .overlay {
                if isTurning { icon(progress).foregroundStyle(checkedIconColor).opacity(turned) }
            }
            .expressiveIconSize(max(geometry.icon, 0))
            .frame(width: max(geometry.container, 0), height: max(geometry.container, 0))
            .background {
                shape
                    .fill(isTurned ? checkedContainerColor : containerColor)
                    .expressiveElevation(isEnabled ? .level3 : .level0)
                    .overlay {
                        if isTurning { shape.fill(checkedContainerColor).opacity(turned) }
                    }
            }
            // The ripple is the page's content colour and not the icon's: `ToggleFloatingActionButton`
            // sets no content colour of its own, so what its ripple finds is the one around it.
            .expressiveStateLayer(contentColor, in: shape, isPressed: isPressed, isEnabled: isEnabled)
            .contentShape(shape)
            .frame(
                width: size.container, height: size.container,
                alignment: ExpressiveToggleFABGeometry.overhang(for: size) > 0 ? .center : alignment
            )
    }

    /// How far one colour has turned into the other, which fades in over the first. The spring goes
    /// past the end and a colour cannot.
    private var turned: Double { min(max(progress, 0), 1) }

    /// Two layers only while there are two colours. At rest the one underneath would show around the
    /// edge of the other, where neither covers a whole pixel.
    private var isTurning: Bool { isEnabled && turned > 0 && turned < 1 }
    private var isTurned: Bool { isEnabled && turned == 1 }

    private var containerColor: Color {
        isEnabled ? overrides.container ?? theme.primaryContainer : theme.onSurface.opacity(ExpressiveStateOpacity.disabledContainer)
    }

    private var checkedContainerColor: Color { overrides.checkedContainer ?? theme.primary }

    private var iconColor: Color {
        isEnabled ? overrides.icon ?? theme.onPrimaryContainer : theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
    }

    private var checkedIconColor: Color { overrides.checkedIcon ?? theme.onPrimary }
}
