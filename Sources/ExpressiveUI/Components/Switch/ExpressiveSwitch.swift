import SwiftUI

// Where the thumb goes, and its colours in each state, are ported from androidx.compose.material3's
// Switch.kt (Apache 2.0).

/// Material 3's `Switch`, which is a different control from the one `Toggle` draws by default.
///
/// It is a `ToggleStyle` so the call sites stay ordinary `Toggle`s and keep their accessibility:
///
/// ```swift
/// Toggle("Reminders", isOn: $isOn)
///     .toggleStyle(.expressive)
/// ```
///
/// This draws a check in the thumb while on. Compose's own default is an empty thumb, and either
/// state can have an icon:
///
/// ```swift
/// .toggleStyle(.expressive(checkedSystemImage: nil))
/// .toggleStyle(.expressive(uncheckedSystemImage: "xmark"))
/// ```
///
/// The colours, sizes and motion are those of `Switch.kt` and `SwitchTokens`.
public struct ExpressiveSwitchStyle: ToggleStyle {
    private let colors: ExpressiveSwitchColors
    private let isInteractive: Bool
    private let checkedContent: AnyView?
    private let uncheckedContent: AnyView?

    /// - Parameters:
    ///   - checkedSystemImage: The icon in the thumb while on, or nil for none.
    ///   - uncheckedSystemImage: The icon while off. With one, the thumb is as large off as on.
    ///   - colors: What to draw in other colours than the theme's.
    ///   - isInteractive: Pass false for a switch that only shows a state: it takes no touches and
    ///     reserves no touch target. Use one inside a `Button` that is a whole row, which then reads
    ///     as the switch. Compose's `onCheckedChange = null`.
    public init(
        checkedSystemImage: String? = "checkmark",
        uncheckedSystemImage: String? = nil,
        colors: ExpressiveSwitchColors = ExpressiveSwitchColors(),
        isInteractive: Bool = true
    ) {
        // Medium is the weight at which a symbol this small is drawn as heavily as Material's icon.
        func icon(_ name: String?) -> AnyView? {
            name.map { name in
                AnyView(
                    Image(systemName: name)
                        // A symbol has a name, which would be read out with a row that is a button.
                        .accessibilityHidden(true)
                        .expressiveIconSize(ExpressiveSwitchGeometry.iconSize, weight: .medium)
                )
            }
        }
        self.colors = colors
        self.isInteractive = isInteractive
        checkedContent = icon(checkedSystemImage)
        uncheckedContent = icon(uncheckedSystemImage)
    }

    /// Puts any view in the thumb, which draws it in the icon's colour. Material's icons are 16pt.
    ///
    /// Leave `unchecked` out for a thumb that is small and empty while off. It is as small for as long as
    /// `unchecked` has nothing in it, as with an `if` that is not met.
    public init<Checked: View, Unchecked: View>(
        colors: ExpressiveSwitchColors = ExpressiveSwitchColors(),
        isInteractive: Bool = true,
        @ViewBuilder checked: () -> Checked,
        @ViewBuilder unchecked: () -> Unchecked = { EmptyView() }
    ) {
        self.colors = colors
        self.isInteractive = isInteractive
        checkedContent = AnyView(checked())
        uncheckedContent = AnyView(unchecked())
    }

    public func makeBody(configuration: Configuration) -> some View {
        // The label has to be drawn, and drawn by the style: a `ToggleStyle` is responsible for the
        // whole control, so one that renders only the switch silently deletes whatever the call
        // site put in the `Toggle`'s body. An empty label leaves a spacer, which keeps the switch at
        // the trailing edge of a row that has laid out its own text.
        let row = ExpressiveLabelled(label: configuration.label) { showsLabel in
            HStack(spacing: 0) {
                if showsLabel {
                    ExpressiveLabelInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 12)) {
                        VStack(alignment: .leading, spacing: 0) { configuration.label }
                    }
                    Spacer(minLength: 0)
                }
                control(configuration)
            }
        }
        if isInteractive {
            // One element for the label and the switch, so that neither is read out twice.
            row.accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
            }
        } else {
            row
        }
    }

    @ViewBuilder
    private func control(_ configuration: Configuration) -> some View {
        if isInteractive {
            Button {
                configuration.isOn.toggle()
            } label: {
                EmptyView()
            }
            .buttonStyle(ExpressivePressStyle { _, isPressed in
                face(isOn: configuration.isOn, isPressed: isPressed)
                    .expressiveInteractiveSize()
            })
        } else {
            face(isOn: configuration.isOn, isPressed: false)
                .allowsHitTesting(false)
        }
    }

    private func face(isOn: Bool, isPressed: Bool) -> some View {
        let content = isOn ? checkedContent : uncheckedContent
        // `ThumbNode` finds out by measuring it. The size of the thumb rests on that.
        return ExpressiveSlotReader(slot: content) { isFilled in
            ExpressiveSwitchFace(isOn: isOn, isPressed: isPressed, content: isFilled ? content : nil, colors: colors)
        }
    }
}

public extension ToggleStyle where Self == ExpressiveSwitchStyle {
    /// Material 3's switch, with a check in the thumb while on. See ``ExpressiveSwitchStyle``.
    static var expressive: ExpressiveSwitchStyle { ExpressiveSwitchStyle() }

    /// Material 3's switch, with the icons and colours of your choice.
    static func expressive(
        checkedSystemImage: String? = "checkmark",
        uncheckedSystemImage: String? = nil,
        colors: ExpressiveSwitchColors = ExpressiveSwitchColors(),
        isInteractive: Bool = true
    ) -> ExpressiveSwitchStyle {
        ExpressiveSwitchStyle(
            checkedSystemImage: checkedSystemImage, uncheckedSystemImage: uncheckedSystemImage,
            colors: colors, isInteractive: isInteractive
        )
    }

    /// Material 3's switch, with any view in the thumb.
    static func expressive<Checked: View, Unchecked: View>(
        colors: ExpressiveSwitchColors = ExpressiveSwitchColors(),
        isInteractive: Bool = true,
        @ViewBuilder checked: () -> Checked,
        @ViewBuilder unchecked: () -> Unchecked = { EmptyView() }
    ) -> ExpressiveSwitchStyle {
        ExpressiveSwitchStyle(colors: colors, isInteractive: isInteractive, checked: checked, unchecked: unchecked)
    }
}

public extension View {
    /// `toggleStyle(_:)` for this one style, which lets a closure after `.expressive` be a whole view builder.
    ///
    /// Swift reads the closures after a leading dot as view builders only where it knows the type before
    /// the dot. SwiftUI's own `toggleStyle(_:)` takes any style, and there an `if` without an `else`, or a
    /// second view, did not compile.
    func toggleStyle(_ style: ExpressiveSwitchStyle) -> some View { styled(style) }

    private func styled(_ style: some ToggleStyle) -> some View { toggleStyle(style) }
}

// MARK: - Colours

/// The colours of a switch, part by part. Compose's `SwitchColors`: whatever is nil comes from the
/// theme.
public struct ExpressiveSwitchColors: Equatable, Sendable {
    public var checkedThumb: Color?
    public var checkedTrack: Color?
    /// Material draws no border while on, so this is clear unless you set it.
    public var checkedBorder: Color?
    public var checkedIcon: Color?
    public var uncheckedThumb: Color?
    public var uncheckedTrack: Color?
    public var uncheckedBorder: Color?
    public var uncheckedIcon: Color?
    public var disabledCheckedThumb: Color?
    public var disabledCheckedTrack: Color?
    public var disabledCheckedBorder: Color?
    public var disabledCheckedIcon: Color?
    public var disabledUncheckedThumb: Color?
    public var disabledUncheckedTrack: Color?
    public var disabledUncheckedBorder: Color?
    public var disabledUncheckedIcon: Color?

    public init(
        checkedThumb: Color? = nil,
        checkedTrack: Color? = nil,
        checkedBorder: Color? = nil,
        checkedIcon: Color? = nil,
        uncheckedThumb: Color? = nil,
        uncheckedTrack: Color? = nil,
        uncheckedBorder: Color? = nil,
        uncheckedIcon: Color? = nil,
        disabledCheckedThumb: Color? = nil,
        disabledCheckedTrack: Color? = nil,
        disabledCheckedBorder: Color? = nil,
        disabledCheckedIcon: Color? = nil,
        disabledUncheckedThumb: Color? = nil,
        disabledUncheckedTrack: Color? = nil,
        disabledUncheckedBorder: Color? = nil,
        disabledUncheckedIcon: Color? = nil
    ) {
        self.checkedThumb = checkedThumb
        self.checkedTrack = checkedTrack
        self.checkedBorder = checkedBorder
        self.checkedIcon = checkedIcon
        self.uncheckedThumb = uncheckedThumb
        self.uncheckedTrack = uncheckedTrack
        self.uncheckedBorder = uncheckedBorder
        self.uncheckedIcon = uncheckedIcon
        self.disabledCheckedThumb = disabledCheckedThumb
        self.disabledCheckedTrack = disabledCheckedTrack
        self.disabledCheckedBorder = disabledCheckedBorder
        self.disabledCheckedIcon = disabledCheckedIcon
        self.disabledUncheckedThumb = disabledUncheckedThumb
        self.disabledUncheckedTrack = disabledUncheckedTrack
        self.disabledUncheckedBorder = disabledUncheckedBorder
        self.disabledUncheckedIcon = disabledUncheckedIcon
    }
}

/// The four colours of one state, resolved against the theme.
///
/// Material makes the disabled ones opaque by laying them over `surface`: a disabled thumb hides the
/// track behind it, and a disabled switch looks the same on a card as on the page. SwiftUI has no
/// `compositeOver` before iOS 18, so a tint keeps the two layers and such a part is drawn twice.
struct ExpressiveSwitchTints: Equatable {
    struct Tint: Equatable {
        var color: Color
        var backing: Color?
    }

    let track: Tint
    let border: Tint
    let thumb: Tint
    let icon: Tint

    /// `DisabledTrackOpacity`, which is not the 10% other disabled containers take.
    static let disabledTrackOpacity = 0.12

    init(isOn: Bool, isEnabled: Bool, custom: ExpressiveSwitchColors, theme: ExpressiveColors) {
        func disabled(_ override: Color?, _ color: Color, _ opacity: Double) -> Tint {
            override.map { Tint(color: $0) } ?? Tint(color: color.opacity(opacity), backing: theme.surface)
        }
        let content = ExpressiveStateOpacity.disabledContent

        switch (isEnabled, isOn) {
        case (true, true):
            track = Tint(color: custom.checkedTrack ?? theme.primary)
            border = Tint(color: custom.checkedBorder ?? .clear)
            thumb = Tint(color: custom.checkedThumb ?? theme.onPrimary)
            icon = Tint(color: custom.checkedIcon ?? theme.onPrimaryContainer)
        case (true, false):
            track = Tint(color: custom.uncheckedTrack ?? theme.surfaceContainerHighest)
            border = Tint(color: custom.uncheckedBorder ?? theme.outline)
            thumb = Tint(color: custom.uncheckedThumb ?? theme.outline)
            icon = Tint(color: custom.uncheckedIcon ?? theme.surfaceContainerHighest)
        case (false, true):
            track = disabled(custom.disabledCheckedTrack, theme.onSurface, Self.disabledTrackOpacity)
            border = Tint(color: custom.disabledCheckedBorder ?? .clear)
            thumb = Tint(color: custom.disabledCheckedThumb ?? theme.surface)
            icon = disabled(custom.disabledCheckedIcon, theme.onSurface, content)
        case (false, false):
            track = disabled(custom.disabledUncheckedTrack, theme.surfaceContainerHighest, Self.disabledTrackOpacity)
            border = disabled(custom.disabledUncheckedBorder, theme.onSurface, Self.disabledTrackOpacity)
            thumb = disabled(custom.disabledUncheckedThumb, theme.onSurface, content)
            icon = disabled(custom.disabledUncheckedIcon, theme.surfaceContainerHighest, content)
        }
    }
}

// MARK: - Drawing

/// Where the thumb is and how big: `ThumbNode.measure`.
struct ExpressiveSwitchGeometry: Equatable {
    /// `TrackWidth`, `TrackHeight` and `TrackOutlineWidth`.
    static let track = CGSize(width: 52, height: 32)
    static let outlineWidth: CGFloat = 2
    /// `SwitchDefaults.IconSize`, and half of `StateLayerSize`.
    static let iconSize: CGFloat = 16
    static let stateLayerRadius: CGFloat = 20

    /// The thumb's diameter.
    let size: CGFloat
    /// From the leading edge of the track to the thumb's.
    let leading: CGFloat

    init(isOn: Bool, isPressed: Bool, hasContent: Bool) {
        // `PressedHandleWidth`, `SelectedHandleWidth` and `UnselectedHandleWidth`. An icon needs the
        // room, so with one the thumb is as large off as on.
        let selected: CGFloat = 24
        size = isPressed ? 28 : (isOn || hasContent ? selected : 16)

        let end = Self.track.width - selected - (Self.track.height - selected) / 2
        switch (isOn, isPressed) {
        case (true, true): leading = end - Self.outlineWidth
        case (true, false): leading = end
        case (false, true): leading = Self.outlineWidth
        case (false, false): leading = (Self.track.height - size) / 2
        }
    }
}

private struct ExpressiveSwitchFace: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveContentColor) private var contentColor
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled

    let isOn: Bool
    let isPressed: Bool
    let content: AnyView?
    let colors: ExpressiveSwitchColors

    @State private var isHovered = false

    /// A switch that is disabled under the finger lets go of it, as `toggleable` does.
    private var isHeld: Bool { isPressed && isEnabled }

    var body: some View {
        let track = ExpressiveCornerShape(.full)
        let tints = ExpressiveSwitchTints(isOn: isOn, isEnabled: isEnabled, custom: colors, theme: theme)

        layers(tints.track) { track.fill($0) }
            .modifier(ExpressiveSwitchColorChange(isOn: isOn, tints: tints))
            .overlay(alignment: .leading) { thumb(tints) }
            .expressiveFocusRing(in: track)
            // Over the thumb and its state layer, as `border` draws it in Compose.
            .overlay {
                layers(tints.border) { track.strokeBorder($0, lineWidth: ExpressiveSwitchGeometry.outlineWidth) }
                    .modifier(ExpressiveSwitchColorChange(isOn: isOn, tints: tints))
                    .allowsHitTesting(false)
            }
            .frame(width: ExpressiveSwitchGeometry.track.width, height: ExpressiveSwitchGeometry.track.height)
            .expressiveMovesAsOne()
            .onHover { isHovered = $0 }
    }

    private func layers<Part: View>(
        _ tint: ExpressiveSwitchTints.Tint, @ViewBuilder _ part: (Color) -> Part
    ) -> some View {
        ZStack {
            if let backing = tint.backing { part(backing) }
            part(tint.color)
        }
    }

    private func thumb(_ tints: ExpressiveSwitchTints) -> some View {
        let geometry = ExpressiveSwitchGeometry(isOn: isOn, isPressed: isHeld, hasContent: content != nil)
        return ZStack {
            layers(tints.thumb) { Circle().fill($0) }
            if let content {
                layers(tints.icon) { content.foregroundStyle($0) }
                    .transition(.identity)
            }
        }
        .modifier(ExpressiveSwitchColorChange(isOn: isOn, tints: tints))
        // Around the thumb and in the colour of what surrounds the switch, not the thumb's own.
        .expressiveStateLayer(
            contentColor, radius: ExpressiveSwitchGeometry.stateLayerRadius,
            isPressed: isPressed, isHovered: isHovered, isEnabled: isEnabled
        )
        .modifier(ExpressiveSwitchThumbPlacement(size: geometry.size, leading: geometry.leading))
        // The thumb is under the finger at once, and springs from there.
        .animation(isHeld ? .expressiveSnap : motion.fastSpatial, value: geometry)
    }
}

/// Compose reads the colours straight from the state: they change in one frame, and only the thumb
/// takes time over it. That holds inside a caller's `withAnimation` too, and when the switch is
/// disabled in one.
private struct ExpressiveSwitchColorChange: ViewModifier {
    let isOn: Bool
    let tints: ExpressiveSwitchTints

    func body(content: Content) -> some View {
        content
            .animation(nil, value: isOn)
            .animation(nil, value: tints)
    }
}

private extension Animation {
    /// Compose's `SnapSpec`, which also ends whatever was under way. A change without an animation
    /// does not: a switch pressed again while its thumb is still travelling would carry the rest of
    /// that journey past the finger. Before iOS 17 and macOS 14 it does.
    static var expressiveSnap: Animation? {
        guard #available(iOS 17.0, macOS 14.0, *) else { return nil }
        return Animation(ExpressiveSnap())
    }
}

@available(iOS 17.0, macOS 14.0, *)
private struct ExpressiveSnap: CustomAnimation {
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? { nil }

    func shouldMerge<V: VectorArithmetic>(
        previous: Animation, value: V, time: TimeInterval, context: inout AnimationContext<V>
    ) -> Bool { true }
}

/// Animates the thumb's size and place as two numbers, as `ThumbNode` does.
///
/// Left to SwiftUI, a change of layout is animated by the shapes that are laid out, with whatever
/// animation reaches them. The thumb's are told not to animate, for the sake of their colours, and
/// would be at the far end before the spring began.
private struct ExpressiveSwitchThumbPlacement: ViewModifier, Animatable {
    var size: CGFloat
    var leading: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(size, leading) }
        set { (size, leading) = (newValue.first, newValue.second) }
    }

    func body(content: Content) -> some View {
        content
            .frame(width: size, height: size)
            .padding(.leading, leading)
    }
}
