import SwiftUI

/// The sizes of a floating action button.
///
/// These are the container's sides. A FAB is square, and the corner and the icon grow with it.
public enum ExpressiveFABSize: CaseIterable, Sendable {
    /// 40. `SmallFloatingActionButton`. It still takes up 48pt, so that it can be hit. Material's
    /// guidance now prefers the larger three.
    case small
    /// 56. `FloatingActionButton`.
    case baseline
    /// 80. `MediumFloatingActionButton`.
    case medium
    /// 96. `LargeFloatingActionButton`.
    case large

    /// `ContainerWidth` and `ContainerHeight` of `FabSmallTokens` and its siblings.
    var container: CGFloat {
        switch self {
        case .small: return 40
        case .baseline: return 56
        case .medium: return 80
        case .large: return 96
        }
    }

    /// `FloatingActionButtonDefaults.LargeIconSize` is 36 where `FabLargeTokens.IconSize` says 32.
    /// Compose calls the token wrong and draws at 36.
    var icon: CGFloat {
        switch self {
        case .small, .baseline: return 24
        case .medium: return 28
        case .large: return 36
        }
    }

    /// The corner out of the scale in effect: 12, 16, 20 and 28 in Material's own.
    func corner(in scale: ExpressiveCornerScale) -> ExpressiveCorner {
        switch self {
        case .small: return scale.medium
        case .baseline: return scale.large
        case .medium: return scale.largeIncreased
        case .large: return scale.extraLarge
        }
    }
}

/// What a floating action button is painted with.
///
/// Name one of the scheme's roles and the content follows it, as `contentColorFor` has it:
///
/// ```swift
/// .buttonStyle(.expressiveFAB(color: .tertiaryContainer))
/// .buttonStyle(.expressiveFAB(color: .role(\.surfaceContainerHigh, content: \.primary)))
/// .buttonStyle(.expressiveFAB(color: .init(container: brand, content: .white)))
/// ```
public struct ExpressiveFABColor: Equatable {
    private enum Source: Equatable {
        case role(KeyPath<ExpressiveColors, Color>)
        case color(Color)

        func color(in colors: ExpressiveColors) -> Color {
            switch self {
            case let .role(role): return colors[keyPath: role]
            case let .color(color): return color
            }
        }
    }

    private let container: Source
    private let content: Source?

    /// Colours of your own. Without `content`, a container that is one of the scheme's roles takes
    /// the content that goes with it, and any other takes the content colour of what it lies on.
    public init(container: Color, content: Color? = nil) {
        self.container = .color(container)
        self.content = content.map(Source.color)
    }

    private init(_ container: KeyPath<ExpressiveColors, Color>, _ content: KeyPath<ExpressiveColors, Color>?) {
        self.container = .role(container)
        self.content = content.map(Source.role)
    }

    /// Any role of the scheme, with the content that goes with it unless you name another.
    public static func role(
        _ container: KeyPath<ExpressiveColors, Color>,
        content: KeyPath<ExpressiveColors, Color>? = nil
    ) -> ExpressiveFABColor {
        ExpressiveFABColor(container, content)
    }

    /// `FabPrimaryContainerTokens`, which is the default.
    public static var primaryContainer: ExpressiveFABColor { .role(\.primaryContainer) }
    /// `FabSecondaryContainerTokens`.
    public static var secondaryContainer: ExpressiveFABColor { .role(\.secondaryContainer) }
    public static var tertiaryContainer: ExpressiveFABColor { .role(\.tertiaryContainer) }
    public static var primary: ExpressiveFABColor { .role(\.primary) }
    public static var secondary: ExpressiveFABColor { .role(\.secondary) }
    public static var tertiary: ExpressiveFABColor { .role(\.tertiary) }
    /// The page's own colour, tinted by how high the button sits so that it still stands off it.
    public static var surface: ExpressiveFABColor { .role(\.surface) }

    func containerColor(in colors: ExpressiveColors) -> Color { container.color(in: colors) }

    /// Nil for a container that is not one of the scheme's roles, and says nothing about its content.
    func contentColor(in colors: ExpressiveColors) -> Color? {
        content?.color(in: colors) ?? colors.contentColor(for: containerColor(in: colors))
    }

    /// How much of `surfaceTint` lies over the container. Compose's `surfaceColorAtElevation`: only
    /// a container that is exactly `surface` is tinted, and by `4.5 ln(elevation + 1) + 2` percent.
    func tint(at elevation: ExpressiveElevation, in colors: ExpressiveColors) -> Double {
        guard containerColor(in: colors) == colors.surface else { return 0 }
        let height: Double
        switch elevation {
        case .level0: return 0
        case .level1: height = 1
        case .level2: height = 3
        case .level3: height = 6
        case .level4: height = 8
        case .level5: height = 12
        }
        return (4.5 * log(height + 1) + 2) / 100
    }
}

public extension ExpressiveStateElevation {
    /// `FloatingActionButtonDefaults.elevation()`, out of `FabPrimaryContainerTokens`.
    static let fab = ExpressiveStateElevation(.level3, hovered: .level4, disabled: .level0)
    /// `loweredElevation()`, for a floating action button that should call for less attention.
    static let loweredFAB = ExpressiveStateElevation(.level1, hovered: .level2, disabled: .level0)
    /// `bottomAppBarFabElevation()`: no shadow at all, for a floating action button on a bar that is
    /// itself raised.
    static let flatFAB = ExpressiveStateElevation(.level0)
}

/// Material 3's floating action button, for the one thing a screen is there to do.
///
/// ```swift
/// Button("Compose", systemImage: "pencil") { compose() }
///     .buttonStyle(.expressiveFAB)
///
/// Button("Add", systemImage: "plus") { add() }
///     .buttonStyle(.expressiveFAB(.large, color: .tertiaryContainer))
/// ```
///
/// It is a `ButtonStyle` so that anything that takes one can be a FAB: a `NavigationLink`, a
/// `ShareLink`, a `PhotosPicker`. Given a `Label` it draws the icon and leaves the title to
/// VoiceOver. A bare `Image` works too, and then needs an `accessibilityLabel`.
///
/// For one that shows its title see ``ExpressiveExtendedFABStyle``, to hide it as the page scrolls
/// see `expressiveFABVisibility(_:)`, and to open a list of actions from it see ``ExpressiveFABMenu``.
public struct ExpressiveFABStyle: ButtonStyle {
    @Environment(\.expressiveCorners) private var corners

    private let size: ExpressiveFABSize
    private let color: ExpressiveFABColor
    private let elevation: ExpressiveStateElevation
    private let shape: AnyShape?

    /// - Parameters:
    ///   - size: How big it is. ``ExpressiveFABSize/baseline`` is Compose's `FloatingActionButton`.
    ///   - color: What it is painted with.
    ///   - elevation: How high it sits in each state. `.loweredFAB` for less emphasis.
    ///   - shape: Something other than the size's own rounded square.
    public init(
        _ size: ExpressiveFABSize = .baseline,
        color: ExpressiveFABColor = .primaryContainer,
        elevation: ExpressiveStateElevation = .fab,
        shape: (any Shape)? = nil
    ) {
        self.size = size
        self.color = color
        self.elevation = elevation
        self.shape = shape.map { AnyShape($0) }
    }

    public func makeBody(configuration: Configuration) -> some View {
        FABLabelLayout(size: size) {
            configuration.label
                .labelStyle(.iconOnly)
                // `expressiveIconSize(_:)` without its frame, which a text would have to fit in.
                .font(.system(size: size.icon * 5 / 6))
                .imageScale(.medium)
        }
        .modifier(
            ExpressiveFABContainer(
                shape: shape ?? AnyShape(ExpressiveCornerShape(size.corner(in: corners))),
                color: color,
                elevation: elevation,
                isPressed: configuration.isPressed
            )
        )
    }
}

public extension ButtonStyle where Self == ExpressiveFABStyle {
    /// Material 3's floating action button at its default size. See ``ExpressiveFABStyle``.
    static var expressiveFAB: ExpressiveFABStyle { ExpressiveFABStyle() }

    /// Material 3's floating action button. See ``ExpressiveFABStyle``.
    static func expressiveFAB(
        _ size: ExpressiveFABSize = .baseline,
        color: ExpressiveFABColor = .primaryContainer,
        elevation: ExpressiveStateElevation = .fab,
        shape: (any Shape)? = nil
    ) -> ExpressiveFABStyle {
        ExpressiveFABStyle(size, color: color, elevation: elevation, shape: shape)
    }
}

/// The container's square with the label in the middle. Compose's `defaultMinSize`: a label with a size
/// of its own that does not fit, such as a text, makes the button larger. One without, such as a
/// resizable image, fills the icon's box.
private struct FABLabelLayout: Layout {
    let size: ExpressiveFABSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let label = subviews.first.map { $0.sizeThatFits(room(for: $0, in: proposal)) } ?? .zero
        return CGSize(width: max(label.width, size.container), height: max(label.height, size.container))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let label = subviews.first else { return }
        label.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: room(for: label, in: proposal))
    }

    private func room(for label: LayoutSubview, in proposal: ProposedViewSize) -> ProposedViewSize {
        let most = label.sizeThatFits(.infinity)
        guard most.width.isFinite, most.height.isFinite else {
            return ProposedViewSize(width: size.icon, height: size.icon)
        }
        return ProposedViewSize(width: proposal.width.map { max($0, size.container) }, height: nil)
    }
}

/// The part every floating action button shares whatever is in it: the container, its shadow, the
/// colour of the content and the ripple. The content brings its own size.
///
/// Not `expressiveSurface(_:paint:elevation:isPressed:)`, which draws corners only. A FAB takes any
/// shape, and Material's own are among them.
struct ExpressiveFABContainer: ViewModifier {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surroundingContentColor
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused

    let shape: AnyShape
    let color: ExpressiveFABColor
    let elevation: ExpressiveStateElevation
    /// Nil for a FAB that has only the one form.
    var isExpanded: Bool?
    let isPressed: Bool

    private struct Look: Equatable {
        let isPressed: Bool
        let isExpanded: Bool?
        let colors: [Color]
    }

    @State private var interactions = ExpressiveInteractions()
    /// Behind `isEnabled` for the one update in which that changes. Its shadow then comes and goes at once.
    @State private var wasEnabled = true

    func body(content: Content) -> some View {
        content
            .expressiveContentColor(contentColor)
            // A `Surface` clips what is in it, which is what hides an extended FAB's text while the
            // container closes over it.
            .clipShape(shape)
            .background { container }
            .expressiveStateLayer(contentColor, in: shape, isPressed: isPressed, isEnabled: isEnabled)
            .onHover { interactions.set(.hover, $0) }
            .onChange(of: isFocused) { interactions.set(.focus, $0) }
            .onChange(of: isPressed) { interactions.set(.press, $0) }
            .onChange(of: isEnabled) { wasEnabled = $0 }
            // A press ends inside an animation of the button's own. An icon that it changes would fade
            // into the next one, and a container that it narrows would trail behind its content.
            .animation(nil, value: Look(isPressed: isPressed, isExpanded: isExpanded, colors: [containerColor, contentColor]))
            // A tap that brings up a snackbar moves the button as well.
            .expressiveMovesAsOne()
            .expressiveInteractiveSize()
    }

    private var container: some View {
        let level = elevation.level(for: interactions.latest, isEnabled: isEnabled)
        return shape
            .fill(containerColor)
            .overlay {
                if isEnabled {
                    // By the resting level only: the tint is the colour of the button, not an answer
                    // to a finger.
                    shape.fill(colors.surfaceTint).opacity(color.tint(at: elevation.resting, in: colors))
                }
            }
            .expressiveElevation(level)
            .animation(interactions.elevationAnimation(isEnabled: isEnabled && wasEnabled), value: level)
    }

    private var containerColor: Color {
        isEnabled ? color.containerColor(in: colors) : colors.onSurface.opacity(ExpressiveStateOpacity.disabledContainer)
    }

    private var contentColor: Color {
        isEnabled
            ? color.contentColor(in: colors) ?? surroundingContentColor
            : colors.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
    }
}
