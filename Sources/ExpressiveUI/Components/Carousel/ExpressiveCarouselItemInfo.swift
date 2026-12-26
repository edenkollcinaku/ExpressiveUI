import SwiftUI

/// What a carousel item can know about itself at the moment: how wide it is, how wide it can get, and
/// which part of it is showing. A port of Compose's `CarouselItemDrawInfo`.
///
/// An item is always laid out at its full width. It looks narrower because the carousel shows only the
/// middle of it, so an item that wants to do something with its own size reads it here rather than
/// from a `GeometryReader`:
///
/// ```swift
/// ExpressiveCarousel(photos, layout: .multiBrowse()) { photo, item in
///     PhotoView(photo)
///         .overlay(alignment: .bottomLeading) {
///             Text(photo.title)
///                 .padding(.leading, item.maskRect.minX + 16)
///                 .opacity(item.size > 120 ? 1 : 0)
///         }
/// }
/// ```
///
/// It changes on every frame of a scroll, so the content that reads it is evaluated on every frame.
public struct ExpressiveCarouselItemInfo: Equatable, Sendable {
    /// How wide the item is now.
    public let size: CGFloat
    /// The narrowest an item gets in this carousel, on its way out of view.
    public let minSize: CGFloat
    /// The widest it gets, which is the width it is laid out at.
    public let maxSize: CGFloat
    /// The part of the item that shows, in the item's own coordinates.
    public let maskRect: CGRect

    init(size: CGFloat, minSize: CGFloat, maxSize: CGFloat, itemSize: CGSize) {
        self.size = size
        self.minSize = minSize
        self.maxSize = maxSize
        maskRect = CGRect(x: (itemSize.width - size) / 2, y: 0, width: size, height: itemSize.height)
    }

    /// `shape`, fitted to the part of the item that shows. Compose's `rememberMaskShape`, for a
    /// background, a gradient or anything else that has to follow the edge of the item.
    public func maskShape<S: Shape>(_ shape: S) -> some Shape {
        ExpressiveMaskShape(shape: shape, maskRect: maskRect)
    }
}

struct ExpressiveMaskShape<S: Shape>: Shape {
    let shape: S
    let maskRect: CGRect

    func path(in rect: CGRect) -> Path {
        let visible = maskRect.offsetBy(dx: rect.minX, dy: rect.minY).intersection(rect)
        return visible.isEmpty ? Path() : shape.path(in: visible)
    }

    /// Mirrored in a right-to-left layout, mask and all, so that `shape` keeps its leading corners
    /// leading. A carousel's own masks are in the middle of the item and come out the same.
    @available(iOS 17.0, macOS 14.0, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }
}

/// The mask of the carousel item a view is in.
private struct CarouselMaskRectKey: EnvironmentKey {
    static let defaultValue: CGRect? = nil
}

extension EnvironmentValues {
    var expressiveCarouselMaskRect: CGRect? {
        get { self[CarouselMaskRectKey.self] }
        set { self[CarouselMaskRectKey.self] = newValue }
    }
}

public extension View {
    /// Clips part of a carousel item to `shape`, fitted to what is showing of the item rather than to
    /// its full width. Compose's `Modifier.maskClip`.
    ///
    /// The carousel rounds its items by itself. Give it an `itemCornerRadius` of 0 and use this when
    /// they should be another shape, or when only part of an item should be clipped at all. Outside a
    /// carousel it clips to the whole view.
    func expressiveCarouselMaskClip<S: Shape>(_ shape: S) -> some View {
        modifier(CarouselMaskClip(shape: shape))
    }

    /// Draws a border just inside `shape`, fitted to what is showing of a carousel item. Compose's
    /// `Modifier.maskBorder`.
    func expressiveCarouselMaskBorder<Style: ShapeStyle, S: Shape>(
        _ style: Style,
        width: CGFloat = 1,
        in shape: S
    ) -> some View {
        modifier(CarouselMaskBorder(style: style, width: width, shape: shape))
    }
}

private struct CarouselMaskClip<S: Shape>: ViewModifier {
    @Environment(\.expressiveCarouselMaskRect) private var maskRect

    let shape: S

    func body(content: Content) -> some View {
        content.clipShape(ExpressiveMaskShape(shape: shape, maskRect: maskRect ?? .infinite))
    }
}

private struct CarouselMaskBorder<Style: ShapeStyle, S: Shape>: ViewModifier {
    @Environment(\.expressiveCarouselMaskRect) private var maskRect

    let style: Style
    let width: CGFloat
    let shape: S

    func body(content: Content) -> some View {
        let mask = ExpressiveMaskShape(shape: shape, maskRect: maskRect ?? .infinite)
        return content.overlay {
            // Twice the width with the outer half cut off, because an arbitrary shape cannot be inset.
            mask
                .stroke(style, lineWidth: width * 2)
                .clipShape(mask)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
