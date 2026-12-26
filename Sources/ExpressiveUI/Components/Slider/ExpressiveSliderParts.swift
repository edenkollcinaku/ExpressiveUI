import SwiftUI

/// Everything a slider draws, at whatever position it is given.
///
/// Animatable, so a value that changes in a `withAnimation` slides to where it is going rather than
/// jumping there. The slider's own drags never animate: a handle on a spring would trail the finger.
/// The size is in it too. Left to SwiftUI, a slider made narrower in an animation has its track at the
/// new width at once and its handles on the way there, each outside its gap.
struct ExpressiveSliderDrawing: View, Animatable {
    @Environment(\.displayScale) private var displayScale
    @Environment(\.expressiveFocusIndication) private var focusIndication
    @Environment(\.expressiveMotion) private var motion

    var geometry: ExpressiveSliderGeometry
    var axis: ExpressiveSliderAxis
    let size: ExpressiveSliderSize
    let palette: ExpressiveSliderPalette
    let slots: ExpressiveSliderSlots
    let values: ExpressiveSliderValues
    let layoutDirection: LayoutDirection
    let active: Set<ExpressiveSliderHandle>
    let focused: ExpressiveSliderHandle?
    /// Where the handles are drawn, as fractions of the bounds.
    var lower: Double?
    var upper: Double

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, CGSize.AnimatableData> {
        get { AnimatablePair(AnimatablePair(lower ?? 0, upper), axis.size.animatableData) }
        set {
            if lower != nil { lower = newValue.first.first }
            upper = newValue.first.second
            axis.size.animatableData = newValue.second
            geometry.length = Swift.max(axis.length - geometry.thumbWidth, 0)
        }
    }

    var body: some View {
        ZStack {
            track
            if let lower { handle(.lower, at: lower) }
            handle(.upper, at: upper)
        }
        .frame(width: axis.size.width, height: axis.size.height)
        // Positions here are already mirrored. The slots get their own direction back.
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - The track

    @ViewBuilder private var track: some View {
        if let track = slots.track {
            let box = axis.size(along: geometry.length, across: size.trackHeight)
            let start = geometry.isCentred ? 0.5 : lower ?? 0
            track(ExpressiveSliderTrackConfiguration(filled: Swift.min(start, upper)...Swift.max(start, upper)))
                .frame(width: box.width, height: box.height)
                .environment(\.layoutDirection, layoutDirection)
        } else {
            Canvas { context, _ in draw(in: &context) }
            if slots.hasIcons { icons }
        }
    }

    private func draw(in context: inout GraphicsContext) {
        context.concatenate(axis.transform)
        // Positions come out of the geometry measured from the track's start, which is half a
        // handle in from the control's edge.
        context.translateBy(x: geometry.thumbWidth / 2, y: 0)

        func fill(_ segment: ExpressiveSliderTrackSegment, _ colour: Color) {
            let path = ExpressiveSliderGeometry.path(for: segment, height: size.trackHeight, centreY: 0)
            context.fill(Path(path), with: .color(colour))
        }
        func dot(at x: CGFloat, size: CGFloat, _ colour: Color) {
            let box = CGRect(x: x - size / 2, y: -size / 2, width: size, height: size)
            context.fill(Path(ellipseIn: box), with: .color(colour))
        }

        for segment in geometry.inactiveSegments(lower: lower, upper: upper) {
            fill(segment, palette.inactiveTrack)
            if let indicator = segment.stopIndicator {
                dot(at: indicator, size: size.stopIndicatorSize, palette.activeTrack)
            }
        }
        if let segment = geometry.activeSegment(lower: lower, upper: upper) {
            fill(segment, palette.activeTrack)
        }
        for tick in geometry.ticks(lower: lower, upper: upper) {
            dot(at: tick.x, size: size.tickSize, tick.isOverActiveTrack ? palette.activeTick : palette.inactiveTick)
        }
    }

    // MARK: - Icons in the track

    private static let iconSize: CGFloat = 20
    private static let iconPadding: CGFloat = 10

    private var icons: some View {
        let inactive = geometry.inactiveSegments(lower: lower, upper: upper).map { ($0, palette.inactiveTick) }
        let active = geometry.activeSegment(lower: lower, upper: upper).map { ($0, palette.activeTick) }
        let runs = inactive + (active.map { [$0] } ?? [])
        return ForEach(Array(runs.enumerated()), id: \.offset) { _, run in
            let (segment, colour) = run
            // The sample measures from the gap and leaves the half handle in it out, so an icon is
            // that much closer to a handle than to the end of the track.
            let start = segment.start - (segment.start > 0 ? geometry.thumbWidth / 2 : 0)
            let end = segment.end + (segment.end < geometry.length ? geometry.thumbWidth / 2 : 0)
            if Self.iconSize < end - start - 2 * Self.iconPadding {
                icon(slots.startIcon, at: start + Self.iconPadding + Self.iconSize / 2, colour)
                icon(slots.endIcon, at: end - Self.iconPadding - Self.iconSize / 2, colour)
            }
        }
    }

    @ViewBuilder private func icon(_ image: Image?, at x: CGFloat, _ colour: Color) -> some View {
        if let image {
            image
                .expressiveIconSize(Self.iconSize)
                .foregroundColor(colour)
                .environment(\.layoutDirection, layoutDirection)
                .position(axis.point(at: geometry.thumbWidth / 2 + x))
        }
    }

    // MARK: - The handles

    private func handle(_ handle: ExpressiveSliderHandle, at fraction: Double) -> some View {
        let box = axis.size(along: size.handleThickness, across: size.handleLength)
        let isActive = active.contains(handle)
        // On a whole pixel, as Compose places it: a 4pt bar blurred at both edges looks 5pt wide.
        let x = (geometry.x(at: fraction) * displayScale).rounded() / displayScale
        return ZStack {
            if let draw = slots.handle {
                draw(ExpressiveSliderHandleConfiguration(
                    value: values[handle],
                    position: handle == .lower ? .lower : .upper,
                    isActive: isActive
                ))
                .environment(\.layoutDirection, layoutDirection)
            } else {
                bar(isActive: isActive)
            }
        }
        .frame(width: box.width, height: box.height)
        .background { ring(isVisible: focused == handle, around: box) }
        .position(axis.point(at: geometry.thumbWidth / 2 + x))
    }

    /// Half as thick while it is held, dragged or focused, about its own middle and at once.
    /// `ThumbContent` has no animation in it.
    private func bar(isActive: Bool) -> some View {
        let thickness = isActive ? size.handleThickness / 2 : size.handleThickness
        let bar = axis.size(along: thickness, across: size.handleLength)
        return ZStack {
            if let backing = palette.handleBacking { ExpressiveCornerShape(.full).fill(backing) }
            ExpressiveCornerShape(.full).fill(palette.handle)
        }
        .frame(width: bar.width, height: bar.height)
        .animation(nil, value: isActive)
    }

    /// `insetFocusRingPadding`, all the way round.
    static let ringPadding: CGFloat = 4

    @ViewBuilder private func ring(isVisible: Bool, around box: CGSize) -> some View {
        if focusIndication == .insetRing {
            ExpressiveFocusRing(shape: ExpressiveCornerShape(.full), isVisible: isVisible)
                .animation(isVisible ? motion.fastSpatial : motion.fastEffects, value: isVisible)
                .frame(width: box.width + 2 * Self.ringPadding, height: box.height + 2 * Self.ringPadding)
        }
    }
}

/// The value over a handle: a plain tooltip, at the size Google's samples give it.
struct ExpressiveSliderValueLabel: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveCorners) private var corners

    let text: Text

    var body: some View {
        ExpressiveSliderLabelWidth { text.expressiveTextStyle(\.bodySmall) }
            .foregroundColor(colors.inverseOnSurface)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(minWidth: 40, minHeight: 25, alignment: .topLeading)
            .background(colors.inverseSurface, in: ExpressiveCornerShape(corners.extraSmall))
            // The samples centre it in 45pt, which is what keeps a short label off the window's edge.
            .frame(minWidth: 45)
            // Around the lot, so that the bubble is measured by its text and not by where it is put.
            .fixedSize()
            // The label may glide to a new place. What it says changes at once.
            .animation(nil, value: text)
            .expressiveMovesAsOne()
            .accessibilityHidden(true)
    }

    /// `SpacingBetweenTooltipAndAnchor`.
    static let spacing: CGFloat = 4

    /// Over the handle, kept inside the window, and under the handle when there is no room above.
    /// `TooltipPositionProviderImpl.abovePositioning`.
    static func origin(for label: CGSize, over handle: CGRect, in window: CGSize, top: CGFloat = 0) -> CGPoint {
        var y = handle.minY - spacing - label.height
        if y < top { y = handle.maxY + spacing }
        return CGPoint(
            x: x(of: label.width, over: handle, in: 0...window.width),
            y: Swift.min(Swift.max(y, 0), Swift.max(window.height - label.height, 0))
        )
    }

    /// Centred on the handle, as far as the room there is allows. A handle that is out of the window
    /// itself, on the next page perhaps, keeps its label rather than leaving it at the edge of this one.
    static func x(of width: CGFloat, over handle: CGRect, in room: ClosedRange<CGFloat>?) -> CGFloat {
        let x = handle.midX - width / 2
        guard let room, room.contains(handle.midX) else { return x }
        return Swift.max(Swift.min(x, room.upperBound - width), room.lowerBound)
    }
}

/// On one line until that takes more than `PlainTooltipMaxWidth`, 200pt with the 8 at each side, and
/// wrapped from there. `frame(maxWidth:)` lets a text that was offered no width keep to its one line.
private struct ExpressiveSliderLabelWidth: Layout {
    private static let widest: CGFloat = 184

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let line = text.sizeThatFits(.unspecified)
        return line.width <= Self.widest ? line : text.sizeThatFits(ProposedViewSize(width: Self.widest, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Reports how wide the window is, which SwiftUI will not say.
///
/// A label that stays is drawn in the slider's place rather than over the window, and with a handle at
/// either end it is wide enough to run off the side of a phone.
struct ExpressiveSliderWindowReader {
    let onChange: (CGFloat) -> Void

    private func anchor() -> ExpressiveAnchorView {
        let view = ExpressiveAnchorView()
        view.onEnterWindow = { read($0) }
        view.onMove = { [weak view] _ in read(view) }
        return view
    }

    private func read(_ view: ExpressiveAnchorView?) {
        #if canImport(UIKit)
        let width = view?.window?.bounds.width
        #else
        let width = view?.window?.contentView?.bounds.width
        #endif
        guard let width else { return }
        // From inside a layout pass, where nothing can be changed.
        DispatchQueue.main.async { onChange(width) }
    }
}

#if canImport(UIKit)
extension ExpressiveSliderWindowReader: UIViewRepresentable {
    func makeUIView(context: Context) -> ExpressiveAnchorView { anchor() }
    func updateUIView(_ view: ExpressiveAnchorView, context: Context) { read(view) }
}
#else
extension ExpressiveSliderWindowReader: NSViewRepresentable {
    func makeNSView(context: Context) -> ExpressiveAnchorView { anchor() }
    func updateNSView(_ view: ExpressiveAnchorView, context: Context) { read(view) }
}
#endif
