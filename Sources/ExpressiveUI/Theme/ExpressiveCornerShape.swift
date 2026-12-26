import SwiftUI

/// The size of one corner: a length, a share of the shape's shorter side, or a mix of the two.
///
/// Compose has the same two kinds — `CornerSize(12.dp)` and `CornerSize(percent = 50)` — and a
/// component that is a pill at rest and a rounded square while pressed animates between them. That
/// is why this carries both numbers at once: a corner halfway from ``full`` to 12pt is
/// `6pt + 25%`, which is exactly the interpolation of the two resolved radii, whatever size the
/// shape turns out to be.
public struct ExpressiveCorner: Equatable, Sendable {
    /// The part of the radius that does not depend on the shape's size.
    public var points: CGFloat
    /// The part that does, as a share of the shorter side. 0.5 is a full corner.
    public var fraction: CGFloat

    public init(points: CGFloat = 0, fraction: CGFloat = 0) {
        self.points = points
        self.fraction = fraction
    }

    /// A corner of a fixed radius.
    public static func points(_ points: CGFloat) -> ExpressiveCorner { ExpressiveCorner(points: points) }
    /// A corner that is a share of the shorter side.
    public static func fraction(_ fraction: CGFloat) -> ExpressiveCorner { ExpressiveCorner(fraction: fraction) }

    /// Square.
    public static let none = ExpressiveCorner()
    /// Fully round: half the shorter side, which makes a pill of a rectangle and a circle of a square.
    public static let full = ExpressiveCorner(fraction: 0.5)

    /// The radius in a shape whose shorter side is `minimumSide`. Never negative, because a spring
    /// that overshoots a small corner would otherwise turn it inside out.
    func radius(minimumSide: CGFloat) -> CGFloat {
        max(points + fraction * minimumSide, 0)
    }
}

extension ExpressiveCorner: ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral {
    public init(floatLiteral value: Double) { self.init(points: value) }
    public init(integerLiteral value: Int) { self.init(points: CGFloat(value)) }
}

extension ExpressiveCorner: Animatable {
    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(points, fraction) }
        set {
            points = newValue.first
            fraction = newValue.second
        }
    }
}

/// A rectangle whose four corners are sized — and animated — one by one. Compose's
/// `RoundedCornerShape`, with the arcs circular as Android draws them rather than continuous.
///
/// Any two of these animate into each other, including from a pill to a fixed corner:
///
/// ```swift
/// ExpressiveCornerShape(isPressed ? .points(8) : .full)
/// ```
///
/// Leading and trailing follow the layout direction.
public struct ExpressiveCornerShape: InsettableShape, Equatable {
    public var topLeading: ExpressiveCorner
    public var topTrailing: ExpressiveCorner
    public var bottomLeading: ExpressiveCorner
    public var bottomTrailing: ExpressiveCorner
    private var inset: CGFloat = 0
    /// The most any corner is rounded, however large the shape. For a full corner with text inside it.
    var maximumRadius: CGFloat = .infinity

    /// The same corner four times.
    public init(_ corner: ExpressiveCorner) {
        self.init(topLeading: corner, topTrailing: corner, bottomLeading: corner, bottomTrailing: corner)
    }

    public init(
        topLeading: ExpressiveCorner = .none,
        topTrailing: ExpressiveCorner = .none,
        bottomLeading: ExpressiveCorner = .none,
        bottomTrailing: ExpressiveCorner = .none
    ) {
        self.topLeading = topLeading
        self.topTrailing = topTrailing
        self.bottomLeading = bottomLeading
        self.bottomTrailing = bottomTrailing
    }

    /// Rounded at the top and `bottom` at the bottom — a sheet, a filled text field.
    public init(top: ExpressiveCorner, bottom: ExpressiveCorner = .none) {
        self.init(topLeading: top, topTrailing: top, bottomLeading: bottom, bottomTrailing: bottom)
    }

    /// Rounded on the leading side and `trailing` on the trailing one — a side sheet, the first
    /// button of a connected group.
    public init(leading: ExpressiveCorner, trailing: ExpressiveCorner = .none) {
        self.init(topLeading: leading, topTrailing: trailing, bottomLeading: leading, bottomTrailing: trailing)
    }

    public typealias AnimatableData = AnimatablePair<
        AnimatablePair<ExpressiveCorner.AnimatableData, ExpressiveCorner.AnimatableData>,
        AnimatablePair<
            AnimatablePair<ExpressiveCorner.AnimatableData, ExpressiveCorner.AnimatableData>,
            CGFloat
        >
    >

    public var animatableData: AnimatableData {
        get {
            AnimatablePair(
                AnimatablePair(topLeading.animatableData, topTrailing.animatableData),
                AnimatablePair(
                    AnimatablePair(bottomLeading.animatableData, bottomTrailing.animatableData),
                    inset
                )
            )
        }
        set {
            topLeading.animatableData = newValue.first.first
            topTrailing.animatableData = newValue.first.second
            bottomLeading.animatableData = newValue.second.first.first
            bottomTrailing.animatableData = newValue.second.first.second
            inset = newValue.second.second
        }
    }

    public func inset(by amount: CGFloat) -> ExpressiveCornerShape {
        var shape = self
        shape.inset += amount
        return shape
    }

    /// The four radii in a shape of `size`, before any inset. Two corners that would meet along a
    /// vertical edge are scaled down together, which is what Compose's `CornerBasedShape` does —
    /// against the shorter side, so that a full corner next to a small one keeps its proportion.
    func radii(in size: CGSize) -> (topLeading: CGFloat, topTrailing: CGFloat, bottomLeading: CGFloat, bottomTrailing: CGFloat) {
        let side = max(min(size.width, size.height), 0)

        func fit(_ top: ExpressiveCorner, _ bottom: ExpressiveCorner) -> (CGFloat, CGFloat) {
            let top = min(top.radius(minimumSide: side), maximumRadius)
            let bottom = min(bottom.radius(minimumSide: side), maximumRadius)
            guard top + bottom > side, top + bottom > 0 else { return (top, bottom) }
            let scale = side / (top + bottom)
            return (top * scale, bottom * scale)
        }

        let leading = fit(topLeading, bottomLeading)
        let trailing = fit(topTrailing, bottomTrailing)
        return (leading.0, trailing.0, leading.1, trailing.1)
    }

    public func path(in rect: CGRect) -> Path {
        let radii = radii(in: rect.size)
        let frame = rect.insetBy(dx: inset, dy: inset)
        guard frame.width > 0, frame.height > 0 else { return Path() }

        func inner(_ radius: CGFloat) -> CGFloat { max(radius - inset, 0) }
        let topLeft = inner(radii.topLeading)
        let topRight = inner(radii.topTrailing)
        let bottomLeft = inner(radii.bottomLeading)
        let bottomRight = inner(radii.bottomTrailing)

        var path = Path()
        path.move(to: CGPoint(x: frame.minX + topLeft, y: frame.minY))
        path.addArc(
            tangent1End: CGPoint(x: frame.maxX, y: frame.minY),
            tangent2End: CGPoint(x: frame.maxX, y: frame.minY + topRight),
            radius: topRight
        )
        path.addArc(
            tangent1End: CGPoint(x: frame.maxX, y: frame.maxY),
            tangent2End: CGPoint(x: frame.maxX - bottomRight, y: frame.maxY),
            radius: bottomRight
        )
        path.addArc(
            tangent1End: CGPoint(x: frame.minX, y: frame.maxY),
            tangent2End: CGPoint(x: frame.minX, y: frame.maxY - bottomLeft),
            radius: bottomLeft
        )
        path.addArc(
            tangent1End: CGPoint(x: frame.minX, y: frame.minY),
            tangent2End: CGPoint(x: frame.minX + topLeft, y: frame.minY),
            radius: topLeft
        )
        path.closeSubpath()
        return path
    }

    /// Mirrored in a right-to-left layout, so the leading corners stay leading.
    @available(iOS 17.0, macOS 14.0, *)
    public var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }
}

/// Material's corner scale. Compose's `Shapes`.
///
/// Components take their corners from here by role, so an app that wants everything squarer or
/// rounder says so once:
///
/// ```swift
/// ContentView()
///     .expressiveCorners(.init(medium: 8, large: 12))
/// ```
///
/// `none` and `full` are not in the scale because they are not a matter of taste.
/// See ``ExpressiveCorner``.
public struct ExpressiveCornerScale: Equatable, Sendable {
    /// 4. A snackbar, a text field's top.
    public var extraSmall: ExpressiveCorner
    /// 8. A chip, a menu.
    public var small: ExpressiveCorner
    /// 12. A card.
    public var medium: ExpressiveCorner
    /// 16. A FAB, a side sheet.
    public var large: ExpressiveCorner
    /// 20.
    public var largeIncreased: ExpressiveCorner
    /// 28. A dialog, a bottom sheet, a date picker.
    public var extraLarge: ExpressiveCorner
    /// 32.
    public var extraLargeIncreased: ExpressiveCorner
    /// 48.
    public var extraExtraLarge: ExpressiveCorner

    public init(
        extraSmall: ExpressiveCorner = 4,
        small: ExpressiveCorner = 8,
        medium: ExpressiveCorner = 12,
        large: ExpressiveCorner = 16,
        largeIncreased: ExpressiveCorner = 20,
        extraLarge: ExpressiveCorner = 28,
        extraLargeIncreased: ExpressiveCorner = 32,
        extraExtraLarge: ExpressiveCorner = 48
    ) {
        self.extraSmall = extraSmall
        self.small = small
        self.medium = medium
        self.large = large
        self.largeIncreased = largeIncreased
        self.extraLarge = extraLarge
        self.extraLargeIncreased = extraLargeIncreased
        self.extraExtraLarge = extraExtraLarge
    }
}

private struct ExpressiveCornersKey: EnvironmentKey {
    static let defaultValue = ExpressiveCornerScale()
}

public extension EnvironmentValues {
    /// The corner scale components take their shapes from.
    var expressiveCorners: ExpressiveCornerScale {
        get { self[ExpressiveCornersKey.self] }
        set { self[ExpressiveCornersKey.self] = newValue }
    }
}

public extension View {
    /// Shapes every ExpressiveUI component beneath this view with `corners`.
    func expressiveCorners(_ corners: ExpressiveCornerScale) -> some View {
        environment(\.expressiveCorners, corners)
    }
}
