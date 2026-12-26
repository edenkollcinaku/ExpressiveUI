import SwiftUI

/// The carousel's look for a row that is not a carousel: an ordinary scroll view, of items as wide as
/// they like, that are masked and drift a little as they leave it. A port of
/// `Modifier.carouselParallaxScrollEffect`.
///
/// ```swift
/// ScrollView(.horizontal) {
///     LazyHStack(spacing: 8) {
///         ForEach(photos) { photo in
///             Image(photo.name).resizable().scaledToFill()
///                 .expressiveCarouselParallaxItem(width: photo.width, height: 205)
///         }
///     }
///     .padding(16)
/// }
/// .expressiveCarouselParallax()
/// ```
public extension View {
    /// Put this on the scroll view. The items inside need to know where its edges are.
    func expressiveCarouselParallax(_ axis: Axis = .horizontal) -> some View {
        modifier(CarouselParallaxViewportModifier(axis: axis))
    }

    /// Sizes an item, and masks it to `shape` as it leaves the scroll view on either side.
    ///
    /// The size is part of the modifier because the mask is measured against it: an item with nothing
    /// around it to say how large it is has no edges to pull in.
    ///
    /// - Parameters:
    ///   - shape: What the item is clipped to, 28pt corners unless told otherwise. It is fitted to what
    ///     is left of the item, so the corners stay corners.
    ///   - border: The colour of a line just inside the shape, if there is to be one.
    func expressiveCarouselParallaxItem<S: Shape>(
        width: CGFloat,
        height: CGFloat,
        in shape: S = ExpressiveCornerShape(.points(28)),
        border: Color? = nil,
        borderWidth: CGFloat = 1
    ) -> some View {
        modifier(
            CarouselParallaxItemModifier(
                size: CGSize(width: width, height: height),
                shape: shape,
                border: border,
                borderWidth: borderWidth
            )
        )
    }
}

/// What the effect does to an item somewhere in the scroll view, along the way it scrolls. A port of
/// `calculateItemInfo`.
struct CarouselParallax: Equatable {
    /// What shows of the item, in its own coordinates.
    var mask: ClosedRange<CGFloat>
    /// How far its content is moved, against the scrolling.
    var translation: CGFloat

    init(itemOffset: CGFloat, itemSize: CGFloat, crossSize: CGFloat, viewportSize: CGFloat) {
        mask = 0...max(itemSize, 0)
        translation = 0
        guard itemSize > 0, itemOffset.isFinite, viewportSize > 0 else { return }

        let intensity = Self.intensity(itemSize: itemSize, crossSize: crossSize)
        let past = itemOffset + itemSize - viewportSize
        if itemOffset < 0 {
            let progress = min(-itemOffset / itemSize, 1)
            mask = lerp(0, itemSize * (1 - intensity), progress)...itemSize
            translation = itemSize * intensity * progress
        } else if past > 0 {
            let progress = min(past / itemSize, 1)
            mask = 0...lerp(itemSize, itemSize * intensity, progress)
            translation = -itemSize * intensity * progress
        }
    }

    /// How much of an item is left when it goes: a quarter of a tall one, half of a wide one.
    /// `getMaskIntensity`, which skips the two ratios its ranges meet at and gives a perfectly square
    /// item a quarter. Here they join up.
    static func intensity(itemSize: CGFloat, crossSize: CGFloat) -> CGFloat {
        guard crossSize > 0 else { return 0.25 }
        let ratio = itemSize / crossSize
        return ratio < 1
            ? lerp(outputMin: 1 / 4, outputMax: 1 / 3, inputMin: 9 / 16, inputMax: 1, value: ratio)
            : lerp(outputMin: 1 / 3, outputMax: 1 / 2, inputMin: 1, inputMax: 16 / 9, value: ratio)
    }
}

/// The scroll view an item is in.
private struct CarouselParallaxViewport: Equatable {
    let space: Namespace.ID
    let axis: Axis
    let size: CGSize
}

private struct CarouselParallaxViewportKey: EnvironmentKey {
    static let defaultValue: CarouselParallaxViewport? = nil
}

private extension EnvironmentValues {
    var carouselParallaxViewport: CarouselParallaxViewport? {
        get { self[CarouselParallaxViewportKey.self] }
        set { self[CarouselParallaxViewportKey.self] = newValue }
    }
}

private struct CarouselParallaxViewportModifier: ViewModifier {
    let axis: Axis

    @Namespace private var space
    @State private var size = CGSize.zero

    func body(content: Content) -> some View {
        content
            .environment(\.carouselParallaxViewport, CarouselParallaxViewport(space: space, axis: axis, size: size))
            .coordinateSpace(name: space)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { size = proxy.size }
                        .onChange(of: proxy.size) { size = $0 }
                }
            }
    }
}

private struct CarouselParallaxItemModifier<S: Shape>: ViewModifier {
    @Environment(\.carouselParallaxViewport) private var viewport
    @Environment(\.layoutDirection) private var layoutDirection

    let size: CGSize
    let shape: S
    let border: Color?
    let borderWidth: CGFloat

    func body(content: Content) -> some View {
        GeometryReader { proxy in
            let effect = effect(proxy)
            let mask = ExpressiveMaskShape(shape: shape, maskRect: effect.mask)

            content
                .environment(\.layoutDirection, layoutDirection)
                .frame(width: size.width, height: size.height)
                .offset(effect.translation)
                // `offset` is mirrored in a right-to-left layout, and the frame was not measured that way.
                .environment(\.layoutDirection, .leftToRight)
                .overlay {
                    if let border {
                        mask
                            .stroke(border, lineWidth: borderWidth * 2)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .clipShape(mask)
                .contentShape(mask)
        }
        .frame(width: size.width, height: size.height)
    }

    private func effect(_ proxy: GeometryProxy) -> (mask: CGRect, translation: CGSize) {
        let bounds = CGRect(origin: .zero, size: size)
        guard let viewport, viewport.size != .zero else { return (bounds, .zero) }
        let frame = proxy.frame(in: .named(viewport.space))

        switch viewport.axis {
        case .horizontal:
            // Measured from the left in either layout direction. Which side is the start of the list
            // makes no difference to an item leaving on it.
            let effect = CarouselParallax(
                itemOffset: frame.minX,
                itemSize: size.width,
                crossSize: crossSize(item: size.height, viewport: viewport.size.height),
                viewportSize: viewport.size.width
            )
            var mask = CGRect(
                x: effect.mask.lowerBound,
                y: 0,
                width: effect.mask.upperBound - effect.mask.lowerBound,
                height: size.height
            )
            if layoutDirection == .rightToLeft, #available(iOS 17.0, macOS 14.0, *) {
                // Shapes are mirrored too, from iOS 17 on.
                mask.origin.x = size.width - mask.maxX
            }
            return (mask, CGSize(width: effect.translation, height: 0))
        case .vertical:
            let effect = CarouselParallax(
                itemOffset: frame.minY,
                itemSize: size.height,
                crossSize: crossSize(item: size.width, viewport: viewport.size.width),
                viewportSize: viewport.size.height
            )
            return (
                CGRect(
                    x: 0,
                    y: effect.mask.lowerBound,
                    width: size.width,
                    height: effect.mask.upperBound - effect.mask.lowerBound
                ),
                CGSize(width: 0, height: effect.translation)
            )
        }
    }

    /// An item's proportions are taken against the row it is in, as `LazyListState`'s version has them,
    /// unless it shares the row: `LazyGridState`'s takes them against the item.
    private func crossSize(item: CGFloat, viewport: CGFloat) -> CGFloat {
        item * 2 > viewport ? viewport : item
    }
}
