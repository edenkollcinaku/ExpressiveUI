import SwiftUI

/// Material 3's badge: a dot that says something is new, or a pill with a number or a word in it.
///
/// It is usually put on the corner of an icon, which `expressiveBadge(_:)` does:
///
/// ```swift
/// Image(systemName: "envelope.fill")
///     .expressiveBadge(unread, accessibilityLabel: "\(unread) unread messages")
/// ```
public struct ExpressiveBadge<Content: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveTypography) private var typography
    @Environment(\.layoutDirection) private var direction
    /// Follows the reader's font size on `labelSmall`'s curve.
    @ScaledMetric(relativeTo: .caption2) private var textScale: CGFloat = 1

    private let color: Color?
    private let contentColor: Color?
    private let content: Content?

    /// A badge around anything you like. Text in it is set in `labelSmall`.
    ///
    /// - Parameters:
    ///   - color: `error` unless you say otherwise.
    ///   - contentColor: Left out, the role that is legible on `color`. When `color` is not a role
    ///     of the theme, that is whatever colour is in effect around the badge.
    public init(color: Color? = nil, contentColor: Color? = nil, @ViewBuilder content: () -> Content) {
        self.init(color: color, contentColor: contentColor, optional: content())
    }

    private init(color: Color?, contentColor: Color?, optional content: Content?) {
        self.color = color
        self.contentColor = contentColor
        self.content = content
    }

    public var body: some View {
        let container = color ?? theme.error
        let shape = ExpressiveCornerShape(.full)
        if let content {
            let label = directed(content)
                .expressiveFont(\.labelSmall)
                .padding(.horizontal, ExpressiveBadgeMetrics.contentPadding)
                .frame(
                    minWidth: ExpressiveBadgeMetrics.largeSize,
                    minHeight: max(ExpressiveBadgeMetrics.largeSize, typography.labelSmall.lineHeight * textScale)
                )
                .background(container, in: shape)
            if let contentColor = contentColor ?? theme.contentColor(for: container) {
                label.expressiveContentColor(contentColor)
            } else {
                label
            }
        } else {
            shape.fill(container)
                .frame(width: ExpressiveBadgeMetrics.size, height: ExpressiveBadgeMetrics.size)
        }
    }

    /// SwiftUI takes a text's direction from its first letter, and "99+" has none. Compose takes it
    /// from the layout, which puts the plus sign on the left when that runs from right to left. The
    /// mark is an invisible letter that does the same.
    @ViewBuilder
    private func directed(_ content: Content) -> some View {
        if direction == .rightToLeft, let text = content as? Text {
            // Added, not interpolated, which would shut each part off in a direction of its own.
            Text(verbatim: "\u{200F}") + text
        } else {
            // One view, whatever the slot holds, so that there is one pill around it.
            HStack(spacing: 0) { content }
        }
    }
}

public extension ExpressiveBadge where Content == EmptyView {
    /// The 6pt dot.
    init(color: Color? = nil) {
        self.init(color: color, contentColor: nil, optional: nil)
    }
}

public extension ExpressiveBadge where Content == Text {
    init(_ text: LocalizedStringKey, color: Color? = nil, contentColor: Color? = nil) {
        self.init(color: color, contentColor: contentColor, optional: Text(text))
    }

    /// A number, or `maximum` and a plus sign for anything over it: 1200 is "999+". Material asks
    /// for four characters at the most, plus sign included.
    init(_ count: Int, maximum: Int = 999, color: Color? = nil, contentColor: Color? = nil) {
        let text = Text(verbatim: ExpressiveBadgeMetrics.text(for: count, maximum: maximum))
        self.init(color: color, contentColor: contentColor, optional: text)
    }
}

public extension View {
    /// Puts a dot on this view's top trailing corner. Compose's `BadgedBox`.
    ///
    /// The view keeps its size and its baselines: the badge is drawn over it and takes up no room.
    ///
    /// - Parameters:
    ///   - isPresented: Whether there is anything new.
    ///   - accessibilityLabel: What the dot means, for someone who cannot see it. A dot without one
    ///     is not read out at all.
    func expressiveBadge(
        _ isPresented: Bool = true, color: Color? = nil, accessibilityLabel: LocalizedStringKey? = nil
    ) -> some View {
        expressiveBadge {
            if isPresented {
                ExpressiveBadge(color: color)
                    .modifier(ExpressiveBadgeLabel(label: accessibilityLabel))
            }
        }
    }

    /// Puts a number on this view's top trailing corner, and nothing at all when it is 0.
    ///
    /// - Parameters:
    ///   - maximum: The largest number shown as itself.
    ///   - accessibilityLabel: Read in place of the number, which means little on its own:
    ///     `"\(count) new notifications"`.
    func expressiveBadge(
        _ count: Int,
        maximum: Int = 999,
        color: Color? = nil,
        contentColor: Color? = nil,
        accessibilityLabel: LocalizedStringKey? = nil
    ) -> some View {
        expressiveBadge {
            if count > 0 {
                ExpressiveBadge(count, maximum: maximum, color: color, contentColor: contentColor)
                    .modifier(ExpressiveBadgeLabel(label: accessibilityLabel))
            }
        }
    }

    /// Puts a word on this view's top trailing corner, or nothing when it is nil.
    func expressiveBadge(
        _ text: LocalizedStringKey?,
        color: Color? = nil,
        contentColor: Color? = nil,
        accessibilityLabel: LocalizedStringKey? = nil
    ) -> some View {
        expressiveBadge {
            if let text {
                ExpressiveBadge(text, color: color, contentColor: contentColor)
                    .modifier(ExpressiveBadgeLabel(label: accessibilityLabel))
            }
        }
    }

    /// Puts a badge of your own on this view's top trailing corner, usually an ``ExpressiveBadge``.
    ///
    /// Anything wider than the 6pt dot is placed as a badge with content is: over the corner rather
    /// than on it. Compose tells the two apart by their width as well.
    func expressiveBadge<Badge: View>(@ViewBuilder badge: () -> Badge) -> some View {
        modifier(ExpressiveBadgeModifier(badge: badge()))
    }
}

extension View {
    /// Keeps the badges beneath this view inside it: a badge too wide for its place moves towards
    /// the leading edge rather than out over the neighbour. Compose's `Modifier.badgeBounds()`, which
    /// a navigation item and a tab put on themselves. Before iOS 17 it does nothing.
    func expressiveBadgeBounds() -> some View {
        coordinateSpace(name: ExpressiveBadgeMetrics.bounds)
    }
}

enum ExpressiveBadgeMetrics {
    /// `BadgeTokens.Size` and `LargeSize`.
    static let size: CGFloat = 6
    static let largeSize: CGFloat = 16
    /// `BadgeWithContentHorizontalPadding`.
    static let contentPadding: CGFloat = 4

    static let bounds = "ExpressiveBadgeBounds"

    /// How far in from the anchor's trailing edge the badge starts, and how far down from its top
    /// the badge ends. `BadgeOffset`, `BadgeWithContentHorizontalOffset` and its vertical pair.
    static func offsets(width: CGFloat) -> (horizontal: CGFloat, vertical: CGFloat) {
        width > size ? (12, 14) : (6, 6)
    }

    static func text(for count: Int, maximum: Int) -> String {
        let style = IntegerFormatStyle<Int>.number.grouping(.never)
        return count > maximum ? maximum.formatted(style) + "+" : count.formatted(style)
    }
}

private struct ExpressiveBadgeLabel: ViewModifier {
    let label: LocalizedStringKey?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let label {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(label))
        } else {
            content
        }
    }
}

private struct ExpressiveBadgeModifier<Badge: View>: ViewModifier {
    @Environment(\.layoutDirection) private var direction
    let badge: Badge

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { anchor in
                let room = room(around: anchor)
                Color.clear.overlay(alignment: .topTrailing) {
                    badge
                        .fixedSize()
                        .alignmentGuide(.trailing) { size in
                            max(ExpressiveBadgeMetrics.offsets(width: size.width).horizontal, size.width - room.trailing)
                        }
                        .alignmentGuide(.top) { size in
                            min(size.height - ExpressiveBadgeMetrics.offsets(width: size.width).vertical, room.top)
                        }
                        // Android's badge is not a surface and lets a touch through to what it is on.
                        .allowsHitTesting(false)
                }
            }
        }
    }

    /// What is left between the anchor and the edges a badge has to stay inside.
    private func room(around anchor: GeometryProxy) -> (top: CGFloat, trailing: CGFloat) {
        guard
            #available(iOS 17.0, macOS 14.0, *),
            let bounds = anchor.bounds(of: .named(ExpressiveBadgeMetrics.bounds))
        else { return (.infinity, .infinity) }
        let trailing = direction == .leftToRight ? bounds.maxX - anchor.size.width : -bounds.minX
        return (-bounds.minY, trailing)
    }
}
