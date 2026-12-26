import SwiftUI

/// Material 3's toggle button: a button that stays on. It is round while it is off, squares up when
/// it is turned on, and takes a stronger colour with it.
///
/// ```swift
/// Toggle("Favourite", isOn: $isFavourite)
///     .toggleStyle(.expressiveButton)
///
/// Toggle(isOn: $isMuted) {
///     Label("Mute", systemImage: isMuted ? "speaker.slash.fill" : "speaker.slash")
/// }
/// .toggleStyle(.expressiveButton(.tonal, size: .medium))
/// ```
///
/// It is a `ToggleStyle`, so the call site stays an ordinary `Toggle` and VoiceOver reads it as one.
public struct ExpressiveToggleButtonStyle: ToggleStyle {
    /// How much weight the button carries, off and on.
    public enum Variant: Sendable {
        /// `ToggleButton`. Quiet while off, `primary` while on.
        case filled
        /// `ElevatedToggleButton`. The same, lifted off a busy surface.
        case elevated
        /// `FilledTonalToggleButton`. `secondaryContainer`, then `secondary`.
        case tonal
        /// `OutlinedToggleButton`. A border while off, `inverseSurface` while on.
        case outlined
    }

    /// `ToggleButtonSize`, which is the button's five.
    public typealias Size = ExpressiveButtonStyle.Size

    private let variant: Variant
    private let size: Size
    private let shape: ExpressiveButtonShape
    private let colors: ExpressiveToggleButtonColors
    private let borderWidth: CGFloat?
    private let elevation: ExpressiveStateElevation?
    private let contentPadding: EdgeInsets?

    /// - Parameters:
    ///   - variant: How much weight the button carries.
    ///   - size: Its height, and everything that goes with it.
    ///   - shape: The corners it has off, on and pressed.
    ///   - colors: Replaces some or all of the variant's colours.
    ///   - borderWidth: The width of the border while off, for a button that has one: 1 unless you say.
    ///     0 takes it away.
    ///   - elevation: Replaces the variant's shadow, state by state.
    ///   - contentPadding: The space around the label, in place of the size's own.
    public init(
        _ variant: Variant = .filled,
        size: Size = .small,
        shape: ExpressiveButtonShape = .round,
        colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors(),
        borderWidth: CGFloat? = nil,
        elevation: ExpressiveStateElevation? = nil,
        contentPadding: EdgeInsets? = nil
    ) {
        self.variant = variant
        self.size = size
        self.shape = shape
        self.colors = colors
        self.borderWidth = borderWidth
        self.elevation = elevation
        self.contentPadding = contentPadding
    }

    public func makeBody(configuration: Configuration) -> some View {
        ExpressiveTogglePress(configuration: configuration) { label, isPressed in
            Container(style: self, label: label, isOn: configuration.isOn, isPressed: isPressed)
        }
    }

    /// The button itself, for a group's segments as well: they are drawn like this and read out in their
    /// own way.
    struct Container<Content: View>: View {
        @Environment(\.expressiveColors) private var theme
        @Environment(\.expressiveCorners) private var corners
        @Environment(\.isEnabled) private var isEnabled

        let style: ExpressiveToggleButtonStyle
        let label: Content
        let isOn: Bool
        let isPressed: Bool

        var body: some View {
            ExpressiveButtonLabel(size: style.size, padding: style.contentPadding, minWidth: nil) { label }
                .modifier(
                    ExpressiveButtonContainer(
                        shape: style.shape.corners(for: style.size, isPressed: isPressed, isOn: isOn, in: corners),
                        palette: style.variant.palette(
                            in: theme, isEnabled: isEnabled, isOn: isOn, overriding: style.colors
                        ),
                        borderWidth: style.borderWidth ?? 1,
                        elevation: style.elevation ?? style.variant.elevation,
                        isPressed: isPressed,
                        isOn: isOn,
                        // `MotionSchemeKeyTokens.FastSpatial`: unlike the button's, this shape bounces.
                        morph: \.fastSpatial,
                        animatesBorder: true
                    )
                )
        }
    }
}

public extension ToggleStyle where Self == ExpressiveToggleButtonStyle {
    /// Material 3's filled toggle button at its default size. See ``ExpressiveToggleButtonStyle``.
    static var expressiveButton: ExpressiveToggleButtonStyle { ExpressiveToggleButtonStyle() }

    /// Material 3's toggle button in a given emphasis and size. See ``ExpressiveToggleButtonStyle``.
    static func expressiveButton(
        _ variant: ExpressiveToggleButtonStyle.Variant,
        size: ExpressiveToggleButtonStyle.Size = .small,
        shape: ExpressiveButtonShape = .round,
        colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors(),
        borderWidth: CGFloat? = nil,
        elevation: ExpressiveStateElevation? = nil,
        contentPadding: EdgeInsets? = nil
    ) -> ExpressiveToggleButtonStyle {
        ExpressiveToggleButtonStyle(
            variant, size: size, shape: shape, colors: colors,
            borderWidth: borderWidth, elevation: elevation, contentPadding: contentPadding
        )
    }
}

/// Replacements for a toggle button's colours, off and on. What is left nil comes from the theme.
/// Compose's `ToggleButtonColors` and `IconToggleButtonColors`, with the border's colour beside the
/// others.
public struct ExpressiveToggleButtonColors: Equatable, Sendable {
    public var container: Color?
    public var content: Color?
    /// Drawn while the button is off. Only an outlined button has one by default. Giving a colour here
    /// gives any button one.
    public var border: Color?
    public var checkedContainer: Color?
    public var checkedContent: Color?
    public var disabledContainer: Color?
    public var disabledContent: Color?
    public var disabledBorder: Color?

    public init(
        container: Color? = nil,
        content: Color? = nil,
        border: Color? = nil,
        checkedContainer: Color? = nil,
        checkedContent: Color? = nil,
        disabledContainer: Color? = nil,
        disabledContent: Color? = nil,
        disabledBorder: Color? = nil
    ) {
        self.container = container
        self.content = content
        self.border = border
        self.checkedContainer = checkedContainer
        self.checkedContent = checkedContent
        self.disabledContainer = disabledContainer
        self.disabledContent = disabledContent
        self.disabledBorder = disabledBorder
    }
}

/// A toggle that is pressed like a button and read out like a toggle.
struct ExpressiveTogglePress<Content: View>: View {
    let configuration: ToggleStyleConfiguration
    @ViewBuilder let draw: (ToggleStyleConfiguration.Label, Bool) -> Content

    var body: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
        }
        .buttonStyle(ExpressivePressStyle { _, isPressed in draw(configuration.label, isPressed) })
        // Compose gives it `Role.Checkbox` and a toggleable state. The nearest thing here is a switch:
        // a label, on or off, and "double tap to toggle".
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}
