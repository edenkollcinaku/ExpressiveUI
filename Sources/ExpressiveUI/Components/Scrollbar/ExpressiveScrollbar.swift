import SwiftUI

// The geometry and the fade are ported from Compose Material3's `Scrollbar.kt`.

public extension View {
    /// Draws Material 3's scrollbar over the view that scrolls beneath this modifier. Compose's
    /// `Modifier.nonInteractiveScrollbar`.
    ///
    /// ```swift
    /// ScrollView {
    ///     LazyVStack { rows }
    /// }
    /// .expressiveScrollbar()
    /// ```
    ///
    /// It only shows where the content is; a finger cannot take hold of it. It appears as soon as
    /// the content moves and fades out once it has been still for a while. Nothing is drawn while
    /// the content fits. The platform's own indicators on that axis are hidden.
    ///
    /// The bar runs down the trailing edge of a view that scrolls vertically and along the bottom of
    /// one that scrolls horizontally, inside the safe area.
    ///
    /// - Parameters:
    ///   - axis: The way the content scrolls.
    ///   - thumbColor: `outline` at 70% when nil.
    ///   - trackColor: What the thumb runs in. Clear, so there is no track to see.
    ///   - thickness: Of the thumb and the track.
    ///   - thumbMinLength: The thumb is no shorter than this. Where the track itself is shorter,
    ///     there is no scrollbar.
    ///   - thumbMaxLengthFraction: The thumb is no longer than this much of the track.
    ///   - fades: False keeps the scrollbar on screen while the content is still.
    ///   - fadeDuration: How long it takes to fade out, in seconds.
    ///   - fadeDelay: How long the content has been still before it does.
    ///   - mainAxisTrackInset: The space at each end of the track.
    ///   - crossAxisTrackInset: The space between the track and the edge it runs along.
    func expressiveScrollbar(
        _ axis: Axis = .vertical,
        thumbColor: Color? = nil,
        trackColor: Color = .clear,
        thickness: CGFloat = 4,
        thumbMinLength: CGFloat = 24,
        thumbMaxLengthFraction: CGFloat = 0.9,
        fades: Bool = true,
        fadeDuration: Double = 0.25,
        fadeDelay: Double = 0.4,
        mainAxisTrackInset: CGFloat = 2,
        crossAxisTrackInset: CGFloat = 0
    ) -> some View {
        modifier(
            ExpressiveScrollbarModifier(
                bar: ExpressiveScrollbar(
                    metrics: ExpressiveScrollMetrics(),
                    axis: axis,
                    thumbColor: thumbColor,
                    trackColor: trackColor,
                    thickness: thickness,
                    thumbMinLength: thumbMinLength,
                    thumbMaxLengthFraction: thumbMaxLengthFraction,
                    mainAxisTrackInset: mainAxisTrackInset,
                    crossAxisTrackInset: crossAxisTrackInset
                ),
                fades: fades,
                fadeDuration: fadeDuration,
                fadeDelay: fadeDelay
            )
        )
    }
}

/// How far some content has scrolled, along one axis. Compose's `ScrollIndicatorState`.
struct ExpressiveScrollMetrics: Equatable {
    /// From the leading or the top edge, whichever way the script runs.
    var offset: CGFloat = 0
    var contentLength: CGFloat = 0
    /// How much of the content can be seen at once.
    var viewportLength: CGFloat = 0

    /// Where the thumb goes in a track, or nil where there is nothing to draw.
    ///
    /// Compose's offset never leaves its range. The platform's does, for as long as the content is
    /// pulled past its end, and the thumb waits at the end of the track meanwhile.
    func thumb(
        inTrackOf track: CGFloat, minLength: CGFloat, maxLengthFraction: CGFloat
    ) -> (offset: CGFloat, length: CGFloat)? {
        guard contentLength > viewportLength, viewportLength > 0, track > 0, track >= minLength else { return nil }
        // A track barely longer than the shortest thumb has a longest thumb that is shorter still.
        // Compose throws there.
        let longest = max(track * min(max(maxLengthFraction, 0), 1), minLength)
        let length = min(max(track * viewportLength / contentLength, minLength), longest)
        let scrolled = min(max(offset / (contentLength - viewportLength), 0), 1)
        return (scrolled * (track - length), length)
    }
}

/// The track and the thumb, for content that has scrolled this far.
struct ExpressiveScrollbar: View {
    @Environment(\.expressiveColors) private var theme

    var metrics: ExpressiveScrollMetrics
    let axis: Axis
    var thumbColor: Color?
    var trackColor: Color = .clear
    var thickness: CGFloat = 4
    var thumbMinLength: CGFloat = 24
    var thumbMaxLengthFraction: CGFloat = 0.9
    var mainAxisTrackInset: CGFloat = 2
    var crossAxisTrackInset: CGFloat = 0

    /// `NonInteractiveScrollbarDefaults.ThumbOpacity`.
    private static let thumbOpacity = 0.7

    var body: some View {
        GeometryReader { proxy in
            let track = (axis == .vertical ? proxy.size.height : proxy.size.width) - mainAxisTrackInset * 2
            if let thumb = metrics.thumb(
                inTrackOf: track, minLength: thumbMinLength, maxLengthFraction: thumbMaxLengthFraction
            ) {
                switch axis {
                case .vertical:
                    ZStack(alignment: .top) {
                        trackColor
                        thumbShape
                            .frame(height: thumb.length)
                            .padding(.top, thumb.offset)
                    }
                    .frame(width: thickness, height: track, alignment: .top)
                    .padding(.vertical, mainAxisTrackInset)
                    .padding(.trailing, crossAxisTrackInset)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topTrailing)
                case .horizontal:
                    ZStack(alignment: .leading) {
                        trackColor
                        thumbShape
                            .frame(width: thumb.length)
                            .padding(.leading, thumb.offset)
                    }
                    .frame(width: track, height: thickness, alignment: .leading)
                    .padding(.horizontal, mainAxisTrackInset)
                    .padding(.bottom, crossAxisTrackInset)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottomLeading)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var thumbShape: some View {
        ExpressiveCornerShape(.full).fill(thumbColor ?? theme.outline.opacity(Self.thumbOpacity))
    }
}

private struct ExpressiveScrollbarModifier: ViewModifier {
    let bar: ExpressiveScrollbar
    let fades: Bool
    let fadeDuration: Double
    let fadeDelay: Double

    @State private var metrics = ExpressiveScrollMetrics()
    @State private var isShown = false
    @State private var stillness = Stillness()

    func body(content: Content) -> some View {
        content
            .scrollIndicators(.hidden, axes: bar.axis == .vertical ? .vertical : .horizontal)
            .modifier(ExpressiveScrollMetricsReader(axis: bar.axis) { read($0) })
            .overlay { current.opacity(isShown || !fades ? 1 : 0) }
            .onDisappear {
                stillness.wait?.cancel()
                stillness.wait = nil
                isShown = false
            }
    }

    private var current: ExpressiveScrollbar {
        var bar = bar
        bar.metrics = metrics
        return bar
    }

    private func read(_ new: ExpressiveScrollMetrics) {
        let old = metrics
        guard new != old else { return }
        metrics = new
        // The first reading is where the content was put, not where it was scrolled to.
        if fades, old.viewportLength > 0, new.offset != old.offset { show() }
    }

    /// Shows the bar at once, and fades it when `fadeDelay` has gone by without another call. One
    /// wait lasts as long as the scrolling does, rather than a new one for every frame of it.
    private func show() {
        stillness.since = Date()
        withTransaction(Transaction(animation: nil)) { isShown = true }
        guard stillness.wait == nil else { return }
        stillness.wait = Task { @MainActor in
            while true {
                let left = fadeDelay - Date().timeIntervalSince(stillness.since)
                guard left > 0 else { break }
                // A minute at a time, for a delay too long to count in nanoseconds.
                try? await Task.sleep(nanoseconds: UInt64(min(left, 60) * 1_000_000_000))
                if Task.isCancelled { return }
            }
            stillness.wait = nil
            // Compose's `tween` without an easing is `FastOutSlowInEasing`.
            withAnimation(ExpressiveEasing.legacy.animation(duration: fadeDuration)) { isShown = false }
        }
    }

    /// A class, so that a scroll does not redraw the view to write down the time.
    private final class Stillness {
        var since = Date.distantPast
        var wait: Task<Void, Never>?
    }
}
