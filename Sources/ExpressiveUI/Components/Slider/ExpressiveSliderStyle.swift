import SwiftUI

/// How big a slider is, and every measurement its track and handle are made of.
///
/// ```swift
/// ExpressiveSlider(value: $volume, size: .medium)
/// ExpressiveSlider(value: $volume, size: ExpressiveSliderSize(trackHeight: 36, trackCorner: 12))
/// ```
///
/// The five named sizes are the ones Material publishes. Compose has no names for them: there the
/// track is given a height and a corner and the handle a size, which is what this holds. All of it is
/// given for a slider lying down; on a vertical one the track's height is its width.
public struct ExpressiveSliderSize: Equatable, Sendable {
    /// `InactiveTrackHeight` and `ActiveTrackHeight`.
    public var trackHeight: CGFloat
    /// The radius of the track's two ends. Nil is half the height, `CornerFull`.
    public var trackCorner: CGFloat?
    /// `HandleHeight`: how far the handle reaches across the track.
    public var handleLength: CGFloat
    /// `HandleWidth`. The handle is a bar rather than a knob. It halves while it is held.
    public var handleThickness: CGFloat
    /// `ActiveHandleLeadingSpace`: what is cut out of the track on each side of the handle. At 0
    /// there is no cut and the handle rides on top of the track.
    public var gap: CGFloat
    /// `TrackInsideCornerSize`: the radius on the side of that cut.
    public var insideCorner: CGFloat
    /// The dot at the end of the track. At 0 there is none, and a stepped slider's last tick takes
    /// its place.
    public var stopIndicatorSize: CGFloat
    /// The dot on each step.
    public var tickSize: CGFloat

    public init(
        trackHeight: CGFloat = 16,
        trackCorner: CGFloat? = nil,
        handleLength: CGFloat = 44,
        handleThickness: CGFloat = 4,
        gap: CGFloat = 6,
        insideCorner: CGFloat = 2,
        stopIndicatorSize: CGFloat = 4,
        tickSize: CGFloat = 4
    ) {
        self.trackHeight = trackHeight
        self.trackCorner = trackCorner
        self.handleLength = handleLength
        self.handleThickness = handleThickness
        self.gap = gap
        self.insideCorner = insideCorner
        self.stopIndicatorSize = stopIndicatorSize
        self.tickSize = tickSize
    }

    /// A 16pt track and a 44pt handle, Material's default.
    public static let extraSmall = ExpressiveSliderSize()
    /// A 24pt track with 8pt corners.
    public static let small = ExpressiveSliderSize(trackHeight: 24, trackCorner: 8)
    /// A 40pt track with 12pt corners, and a 52pt handle.
    public static let medium = ExpressiveSliderSize(trackHeight: 40, trackCorner: 12, handleLength: 52)
    /// A 56pt track with 16pt corners, and a 68pt handle.
    public static let large = ExpressiveSliderSize(trackHeight: 56, trackCorner: 16, handleLength: 68)
    /// A 96pt track with 28pt corners, and a 108pt handle.
    public static let extraLarge = ExpressiveSliderSize(trackHeight: 96, trackCorner: 28, handleLength: 108)

    var cornerSize: CGFloat { trackCorner ?? trackHeight / 2 }
}

/// Where a slider fills from.
public enum ExpressiveSliderOrigin: Sendable {
    /// From the lower bound up to the handle.
    case start
    /// From the middle of the track out to the handle, for a value that can go either way: a balance,
    /// a temperature, an exposure. Compose's `CenteredTrack`.
    case center
}

/// The colours of one slider, for when it has to differ from the theme. Compose's `SliderColors`.
///
/// ```swift
/// ExpressiveSlider(value: $red, colors: ExpressiveSliderColors(handle: .red, activeTrack: .red))
/// ```
///
/// Whatever is left nil comes from ``ExpressiveColors``. The stop indicator is the active track's
/// colour.
public struct ExpressiveSliderColors: Equatable, Sendable {
    public var handle: Color?
    public var activeTrack: Color?
    /// A step's dot where the track is filled.
    public var activeTick: Color?
    public var inactiveTrack: Color?
    /// A step's dot where it is not.
    public var inactiveTick: Color?
    public var disabledHandle: Color?
    public var disabledActiveTrack: Color?
    public var disabledActiveTick: Color?
    public var disabledInactiveTrack: Color?
    public var disabledInactiveTick: Color?

    public init(
        handle: Color? = nil,
        activeTrack: Color? = nil,
        activeTick: Color? = nil,
        inactiveTrack: Color? = nil,
        inactiveTick: Color? = nil,
        disabledHandle: Color? = nil,
        disabledActiveTrack: Color? = nil,
        disabledActiveTick: Color? = nil,
        disabledInactiveTrack: Color? = nil,
        disabledInactiveTick: Color? = nil
    ) {
        self.handle = handle
        self.activeTrack = activeTrack
        self.activeTick = activeTick
        self.inactiveTrack = inactiveTrack
        self.inactiveTick = inactiveTick
        self.disabledHandle = disabledHandle
        self.disabledActiveTrack = disabledActiveTrack
        self.disabledActiveTick = disabledActiveTick
        self.disabledInactiveTrack = disabledInactiveTrack
        self.disabledInactiveTick = disabledInactiveTick
    }
}

/// The five colours a slider paints with, resolved for the state it is in. `defaultSliderColors`.
///
/// Material names a role for every part in every state, so disabled is not the whole control at one
/// opacity: the two tracks fade by different amounts — 38% for the active one and 12% for the
/// inactive — which keeps the filled part readable as the filled part.
struct ExpressiveSliderPalette: Equatable {
    let handle: Color
    /// Laid under the handle. A disabled handle is `onSurface` at 38% *over the surface*, an opaque
    /// colour, so that it looks the same on a card and does not darken where two of them overlap.
    let handleBacking: Color?
    /// The stop indicator too.
    let activeTrack: Color
    let inactiveTrack: Color
    /// Each tick is the other track's colour, which is the one that shows against its own.
    let activeTick: Color
    let inactiveTick: Color

    init(theme: ExpressiveColors, overrides: ExpressiveSliderColors = .init(), isEnabled: Bool) {
        if isEnabled {
            handle = overrides.handle ?? theme.primary
            handleBacking = nil
            activeTrack = overrides.activeTrack ?? theme.primary
            inactiveTrack = overrides.inactiveTrack ?? theme.secondaryContainer
            activeTick = overrides.activeTick ?? theme.secondaryContainer
            inactiveTick = overrides.inactiveTick ?? theme.primary
        } else {
            let strong = theme.onSurface.opacity(0.38)
            let faint = theme.onSurface.opacity(0.12)
            handle = overrides.disabledHandle ?? strong
            handleBacking = overrides.disabledHandle == nil ? theme.surface : nil
            activeTrack = overrides.disabledActiveTrack ?? strong
            inactiveTrack = overrides.disabledInactiveTrack ?? faint
            activeTick = overrides.disabledActiveTick ?? faint
            inactiveTick = overrides.disabledInactiveTick ?? strong
        }
    }
}

// MARK: - Slots

/// What a slider's handle is standing for, given to whatever draws one in its place.
public struct ExpressiveSliderHandleConfiguration {
    /// Which of a range slider's handles it is. A slider with one handle has only the upper.
    public enum Position: Sendable {
        case lower, upper
    }

    public let value: Double
    public let position: Position
    /// Held, dragged or focused: when Material's own handle narrows.
    public let isActive: Bool
}

/// How much of a slider is filled, given to whatever draws a track in place of Material's.
public struct ExpressiveSliderTrackConfiguration {
    /// The filled part, as fractions of the track counted from its lower bound. On a slider with one
    /// handle it begins at 0, or ends or begins at a half if the slider fills from its centre.
    public let filled: ClosedRange<Double>
}

/// The parts of a slider a caller has replaced or added.
struct ExpressiveSliderSlots {
    var handle: ((ExpressiveSliderHandleConfiguration) -> AnyView)?
    var track: ((ExpressiveSliderTrackConfiguration) -> AnyView)?
    var startIcon: Image?
    var endIcon: Image?
    var valueLabel: ((Double) -> Text)?
    var keepsValueLabel = false

    var hasIcons: Bool { startIcon != nil || endIcon != nil }
}

private struct ExpressiveSliderSlotsKey: EnvironmentKey {
    static let defaultValue = ExpressiveSliderSlots()
}

extension EnvironmentValues {
    var expressiveSliderSlots: ExpressiveSliderSlots {
        get { self[ExpressiveSliderSlotsKey.self] }
        set { self[ExpressiveSliderSlotsKey.self] = newValue }
    }
}

public extension View {
    /// Shows the value in a label over the handle of every ExpressiveUI slider beneath this view.
    ///
    /// ```swift
    /// ExpressiveSlider(value: $volume, in: 0...100)
    ///     .expressiveSliderValueLabel { Text($0, format: .number.precision(.fractionLength(0))) }
    /// ```
    ///
    /// It is there while the handle is held, dragged or pointed at, and it is what VoiceOver reads as
    /// the value. Compose's `Label` around a slider's thumb.
    ///
    /// - Parameter isPersistent: Keeps the label there. A label that comes and goes is drawn over the
    ///   whole window; one that stays is drawn in place, so leave 29pt above the slider for it.
    func expressiveSliderValueLabel(
        isPersistent: Bool = false,
        _ label: @escaping (Double) -> Text
    ) -> some View {
        transformEnvironment(\.expressiveSliderSlots) {
            $0.valueLabel = label
            $0.keepsValueLabel = isPersistent
        }
    }

    /// Sets an icon into each end of the track's runs, for a track tall enough to hold them: 36pt or
    /// more.
    ///
    /// ```swift
    /// ExpressiveSlider(value: $volume, size: .medium)
    ///     .expressiveSliderTrackIcons(start: Image(systemName: "speaker"), end: Image(systemName: "speaker.wave.3"))
    /// ```
    ///
    /// Each is 20pt, 10pt in from the end of its run and in the colour of a tick, and leaves with the
    /// run when that gets too short for it. They stand where the stop indicators would, so there are
    /// none of those. Google's `SliderWithTrackIconsSample`.
    func expressiveSliderTrackIcons(start: Image? = nil, end: Image? = nil) -> some View {
        transformEnvironment(\.expressiveSliderSlots) {
            $0.startIcon = start
            $0.endIcon = end
        }
    }

    /// Draws `handle` in place of Material's bar. Compose's `thumb` slot.
    ///
    /// It is centred in the box ``ExpressiveSliderSize`` gives the handle, which is what the gap in
    /// the track and the slider's height are measured from.
    func expressiveSliderHandle<Handle: View>(
        @ViewBuilder _ handle: @escaping (ExpressiveSliderHandleConfiguration) -> Handle
    ) -> some View {
        transformEnvironment(\.expressiveSliderSlots) { $0.handle = { AnyView(handle($0)) } }
    }

    /// Draws `track` in place of Material's, in the box the track has. Compose's `track` slot.
    func expressiveSliderTrack<Track: View>(
        @ViewBuilder _ track: @escaping (ExpressiveSliderTrackConfiguration) -> Track
    ) -> some View {
        transformEnvironment(\.expressiveSliderSlots) { $0.track = { AnyView(track($0)) } }
    }
}
