import SwiftUI

public extension View {
    /// Shows where this view's content will be while it is still loading, and fades the content in
    /// over that once it is there. Material's skeleton loader.
    ///
    /// ```swift
    /// ArticleRow(article ?? .placeholder)
    ///     .expressiveSkeleton(article == nil)
    /// ```
    ///
    /// The shapes are SwiftUI's own redaction, so text becomes bars of its own length and a view
    /// marked `.unredacted()` stays as it is. Give it something of about the right size to draw.
    ///
    /// The view is drawn twice while it loads, once as it will be and once as shapes, so start the
    /// loading from outside it: a `task` within would run twice.
    ///
    /// - Parameter label: What VoiceOver reads in place of the shapes.
    func expressiveSkeleton(_ isLoading: Bool = true, label: Text = Text("Loading")) -> some View {
        modifier(ExpressiveSkeletonModifier(isLoading: isLoading, label: label))
    }
}

/// The band that crosses a skeleton.
///
/// Material asks for a subtle pulse from the top left to the bottom right and publishes no numbers
/// for it, so the timing is this library's: one second to cross and half of one to rest, off its
/// own duration scale.
enum ExpressiveSkeletonPulse {
    static let crossing = ExpressiveDuration.extraLong4
    static let period = ExpressiveDuration.extraLong4 + ExpressiveDuration.long2
    /// How wide the band is and how far it takes the shapes towards the surface behind them.
    static let width: CGFloat = 0.6
    static let strength = 0.6

    /// Where the band begins along the diagonal, or nil while it rests. It starts and ends just
    /// outside. Taken off the clock, so that every skeleton on the screen pulses together.
    static func position(at date: Date) -> CGFloat? {
        let elapsed = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period)
        let elapsedInPeriod = elapsed < 0 ? elapsed + period : elapsed
        guard elapsedInPeriod < crossing else { return nil }
        return -width + (1 + width) * CGFloat(elapsedInPeriod / crossing)
    }
}

private struct ExpressiveSkeletonModifier: ViewModifier {
    let isLoading: Bool
    let label: Text

    func body(content: Content) -> some View {
        // Side by side in the layout, and not one behind the other: redacted text is a few percent
        // wider than it was, and what takes one more line for it needs the room.
        ZStack(alignment: .topLeading) {
            if isLoading {
                content
                    .redacted(reason: .placeholder)
                    .modifier(ExpressiveSkeletonPulseModifier())
                    .allowsHitTesting(false)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .transition(
                        .asymmetric(
                            insertion: .opacity.animation(ExpressiveSkeletonFade.content),
                            removal: .opacity.animation(ExpressiveSkeletonFade.shapes)
                        )
                    )
            }
            content
                .expressiveAccessibilityHidden(isLoading)
                // The opacity alone. What has loaded is not to be seen growing out of the placeholder.
                .modifier(ExpressiveStill(opacity: isLoading ? 0 : 1).animation(ExpressiveSkeletonFade.content))
        }
    }
}

enum ExpressiveSkeletonFade {
    /// Quickly, and over the shapes.
    static let content = Animation.expressiveStandardDecelerate
    /// Only once the content is most of the way there. Fading both at once would let what is behind
    /// show through a card that is opaque before and after.
    static let shapes = Animation.linear(duration: ExpressiveDuration.short2).delay(ExpressiveDuration.short2)
}

private struct ExpressiveSkeletonPulseModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    TimelineView(.animation) { timeline in
                        ExpressiveSkeletonBand(position: ExpressiveSkeletonPulse.position(at: timeline.date))
                    }
                    // Over the shapes only, and not over the gaps between them.
                    .blendMode(.sourceAtop)
                }
            }
            .compositingGroup()
    }
}

struct ExpressiveSkeletonBand: View {
    @Environment(\.expressiveColors) private var colors
    let position: CGFloat?

    var body: some View {
        if let position {
            let end = position + ExpressiveSkeletonPulse.width
            LinearGradient(
                stops: [
                    .init(color: colors.surface.opacity(0), location: 0),
                    .init(color: colors.surface.opacity(ExpressiveSkeletonPulse.strength), location: 0.5),
                    .init(color: colors.surface.opacity(0), location: 1),
                ],
                startPoint: UnitPoint(x: position, y: position), endPoint: UnitPoint(x: end, y: end)
            )
        }
    }
}
