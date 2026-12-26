import SwiftUI

// Ported from Compose Material3's `ScrollField.kt`.

/// The colours of an ``ExpressiveScrollField``. One left nil is the theme's.
/// Compose's `ScrollFieldColors`.
public struct ExpressiveScrollFieldColors: Equatable, Sendable {
    /// `surfaceContainerLowest`.
    public var container: Color?
    /// The values either side of the chosen one. `outline`.
    public var content: Color?
    /// The value in the middle. `onSurface`.
    public var selectedContent: Color?
    /// `surfaceContainerLowest` at 38%, whatever `container` is.
    public var disabledContainer: Color?
    /// `onSurface` at 38%.
    public var disabledContent: Color?
    /// `onSurface` at 38%.
    public var disabledSelectedContent: Color?

    public init(
        container: Color? = nil,
        content: Color? = nil,
        selectedContent: Color? = nil,
        disabledContainer: Color? = nil,
        disabledContent: Color? = nil,
        disabledSelectedContent: Color? = nil
    ) {
        self.container = container
        self.content = content
        self.selectedContent = selectedContent
        self.disabledContainer = disabledContainer
        self.disabledContent = disabledContent
        self.disabledSelectedContent = disabledSelectedContent
    }

    func container(in theme: ExpressiveColors, isEnabled: Bool) -> Color {
        isEnabled
            ? container ?? theme.surfaceContainerLowest
            : disabledContainer ?? theme.surfaceContainerLowest.opacity(ExpressiveStateOpacity.disabledContent)
    }

    func content(in theme: ExpressiveColors, isSelected: Bool, isEnabled: Bool) -> Color {
        guard isEnabled else {
            return (isSelected ? disabledSelectedContent : disabledContent)
                ?? theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
        }
        return isSelected ? selectedContent ?? theme.onSurface : content ?? theme.outline
    }
}

/// Material 3's scroll field: a wheel of numbers that goes round for ever, with the chosen one in
/// the middle.
///
/// ```swift
/// ExpressiveScrollField("Hour", selection: $hour, in: 0...23)
///     .frame(width: 100, height: 120)
/// ```
///
/// Drag it, tap the value above or below, or change `selection`. The selection follows the wheel:
/// it is whichever value is nearest the middle, during a drag as well as after one.
///
/// Numbers are drawn with two digits at least. For anything else, draw the values yourself. The
/// range is then whatever you count with:
///
/// ```swift
/// ExpressiveScrollField("Unit", selection: $unit, in: 0...1) { index, isSelected in
///     ExpressiveScrollFieldItem(Text(["L", "oz"][index]), isSelected: isSelected)
/// } valueLabel: {
///     Text(["Litres", "Ounces"][$0])
/// }
/// ```
///
/// Give it a size. Values are 66⅔pt apart, so 200pt shows three whole ones, which is Compose's
/// `ScrollFieldHeight`, and 120 shows the chosen one and the edges of its neighbours.
public struct ExpressiveScrollField<Item: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveCorners) private var corners
    /// What the ripple and the focus are drawn in: `ripple()` takes `LocalContentColor`.
    @Environment(\.expressiveContentColor) private var contentColor
    @Environment(\.isEnabled) private var isEnabled
    /// The room between two values grows with their text.
    @ScaledMetric(relativeTo: .largeTitle) private var textScale = 1.0

    private let title: Text
    private let selection: Binding<Int>
    private let range: ClosedRange<Int>
    private let colors: ExpressiveScrollFieldColors
    private let onEditingChanged: (Bool) -> Void
    private let item: (Int, Bool) -> Item
    private let valueLabel: (Int) -> Text

    @State private var wheel: ExpressiveScrollFieldWheel
    @State private var drag: ExpressiveScrollFieldDrag?
    @State private var change = Changes()

    /// A field that draws its values your way.
    ///
    /// - Parameters:
    ///   - title: What the field selects, for VoiceOver. The wheel has no ends, so say the range
    ///     here where it is not plain from the title: "Year, 2000 to 2025".
    ///   - selection: The chosen value. Set inside `withAnimation` it scrolls the wheel there, and
    ///     set plainly it moves it at once.
    ///   - range: Every value, in order. The first follows the last.
    ///   - colors: What to draw in other than the theme's colours.
    ///   - onEditingChanged: Called with true when the wheel starts to move and false once it is
    ///     still, whatever moved it.
    ///   - item: Draws a value, given whether it is the one in the middle.
    ///   - valueLabel: What VoiceOver says for a value. Say what `item` draws.
    public init(
        _ title: Text,
        selection: Binding<Int>,
        in range: ClosedRange<Int>,
        colors: ExpressiveScrollFieldColors = .init(),
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        @ViewBuilder item: @escaping (_ value: Int, _ isSelected: Bool) -> Item,
        valueLabel: @escaping (_ value: Int) -> Text = Self.number
    ) {
        self.title = title
        self.selection = selection
        self.range = range
        self.colors = colors
        self.onEditingChanged = onEditingChanged
        self.item = item
        self.valueLabel = valueLabel
        _wheel = State(initialValue: ExpressiveScrollFieldWheel(option: selection.wrappedValue - range.lowerBound, of: range.count))
    }

    /// A field that draws its values your way.
    public init(
        _ title: LocalizedStringKey,
        selection: Binding<Int>,
        in range: ClosedRange<Int>,
        colors: ExpressiveScrollFieldColors = .init(),
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        @ViewBuilder item: @escaping (_ value: Int, _ isSelected: Bool) -> Item,
        valueLabel: @escaping (_ value: Int) -> Text = Self.number
    ) {
        self.init(
            Text(title), selection: selection, in: range, colors: colors, onEditingChanged: onEditingChanged,
            item: item, valueLabel: valueLabel
        )
    }

    /// `toLocalString()`: the number in the reader's own digits, and ungrouped, since most of what is
    /// picked on a wheel is a year or a time.
    public static func number(_ value: Int) -> Text {
        Text(value, format: .number.grouping(.never))
    }

    public var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(minimumInterval: nil, paused: !wheel.isGliding)) { timeline in
                let position = wheel.position(at: timeline.date)
                values(around: position, in: proxy.size)
                    .onChange(of: Int(position.rounded())) { publish(page: $0) }
                    .onChange(of: wheel.hasArrived(at: timeline.date)) { if $0 { settle() } }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(idealWidth: 100, idealHeight: ExpressiveScrollFieldWheel.fieldHeight)
        .clipped()
        .background(colors.container(in: theme, isEnabled: isEnabled), in: shape)
        .contentShape(Rectangle())
        .overlay { ScrollFieldFocus(color: contentColor, shape: shape, isEnabled: isEnabled, step: step) }
        .modifier(ScrollFieldDragging(isEnabled: isEnabled, began: grab, moved: pull, ended: release))
        .modifier(ScrollFieldWheelScrolling(isEnabled: isEnabled, began: grab, moved: pull, ended: release, step: step))
        .environment(\.expressiveScrollFieldColors, colors)
        // Reads whether the change to the selection was made in `withAnimation`.
        .transaction { [change] in change.isAnimated = $0.animation != nil }
        .onChange(of: selection.wrappedValue) { select($0) }
        .onChange(of: range) { range in
            wheel = ExpressiveScrollFieldWheel(option: selection.wrappedValue - range.lowerBound, of: range.count)
        }
        .onChange(of: isMoving) { onEditingChanged($0) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(valueLabel(value(of: wheel.targetPage)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
        }
    }

    /// `ScrollFieldDefaults.shape`.
    private var shape: ExpressiveCornerShape { ExpressiveCornerShape(corners.large) }
    private var pageLength: CGFloat { ExpressiveScrollFieldWheel.pageLength * max(textScale, 1) }
    private var isMoving: Bool { drag != nil || wheel.isGliding }

    private func value(of page: Int) -> Int { range.lowerBound + wheel.option(of: page) }

    private func values(around position: Double, in size: CGSize) -> some View {
        let reach = Double(size.height / pageLength) / 2 + 0.5
        let pages = Int((position - reach).rounded(.up))...Int((position + reach).rounded(.down))
        return ZStack {
            ForEach(pages, id: \.self) { page in
                Button { glide(to: page) } label: {
                    item(value(of: page), page == Int(position.rounded()))
                        .frame(height: pageLength)
                }
                .buttonStyle(ExpressivePressStyle { label, isPressed in
                    label
                        .contentShape(Rectangle())
                        .expressiveStateLayer(contentColor, in: Rectangle(), isPressed: isPressed, isEnabled: isEnabled)
                })
                .modifier(OutOfFocus())
                // Not `offset`, which moves the text itself, and an item that animates its text would
                // then animate the scrolling as well.
                .transformEffect(CGAffineTransform(translationX: 0, y: CGFloat(Double(page) - position) * pageLength))
            }
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: Moving

    private func publish(page: Int) {
        let new = value(of: page)
        // On its way to what the caller asked for, the wheel does not say what it passes.
        guard !change.isAnswering, new != selection.wrappedValue else { return }
        change.published.append(new)
        selection.wrappedValue = new
    }

    private func select(_ new: Int) {
        // The wheel's own values come back here, by which time a fast wheel is at another one.
        if isMoving, let echo = change.published.firstIndex(of: new) {
            change.published.removeSubrange(...echo)
            return
        }
        let now = wheel.position(at: Date())
        guard new != value(of: Int(now.rounded())) else { return }
        drag = nil
        let page = wheel.page(of: new - range.lowerBound, near: Int(now.rounded()))
        if change.isAnimated {
            glide(to: page)
            change.isAnswering = wheel.isGliding
        } else {
            wheel.rest(at: Double(page))
        }
    }

    private func step(_ pages: Int) {
        guard isEnabled else { return }
        glide(to: wheel.targetPage + pages)
    }

    private func glide(to page: Int) {
        change.isAnswering = false
        wheel.glide(to: page, spring: ExpressiveScrollFieldWheel.scrollStiffness, at: Date())
        if !wheel.isGliding { settle() }
    }

    private func settle() {
        let page = wheel.targetPage
        wheel.rest(at: Double(page))
        change.isAnswering = false
        publish(page: page)
        change.published = []
        // A binding may turn a value down. The wheel goes back to the one it kept.
        let kept = selection.wrappedValue
        if kept != value(of: page), range.contains(kept) {
            wheel.glide(
                to: wheel.page(of: kept - range.lowerBound, near: page),
                spring: ExpressiveScrollFieldWheel.scrollStiffness, at: Date()
            )
        }
    }

    private func grab() {
        let position = wheel.position(at: Date())
        change.isAnswering = false
        wheel.rest(at: position)
        drag = ExpressiveScrollFieldDrag(start: position)
    }

    private func pull(_ distance: CGFloat) {
        guard let drag else { return }
        wheel.rest(at: drag.start - Double(distance / pageLength))
    }

    /// - Parameters:
    ///   - travel: How far the finger has gone since it landed, slop and all.
    ///   - velocity: In points a second. Down is positive for both.
    private func release(travel: CGFloat, velocity: CGFloat) {
        guard drag != nil else { return }
        drag = nil
        let position = wheel.position(at: Date())
        wheel.glide(
            to: ExpressiveScrollFieldWheel.snapPage(
                from: position, travel: Double(-travel / pageLength), velocity: Double(-velocity)
            ),
            spring: ExpressiveScrollFieldWheel.snapStiffness,
            velocity: Double(-velocity / pageLength),
            at: Date()
        )
        if !wheel.isGliding { settle() }
    }

    /// A class, so that writing to it while the view updates does not update it again.
    private final class Changes {
        /// Whether the last update was made in `withAnimation`.
        var isAnimated = false
        /// Whether the wheel is on its way to a selection the caller made.
        var isAnswering = false
        /// What the wheel has written to the selection and not yet heard back.
        var published: [Int] = []
    }
}

public extension ExpressiveScrollField where Item == ExpressiveScrollFieldItem {
    /// A field of numbers.
    ///
    /// - Parameters:
    ///   - title: What the field selects, for VoiceOver.
    ///   - selection: The chosen value. Set inside `withAnimation` it scrolls the wheel there, and
    ///     set plainly it moves it at once.
    ///   - range: Every value, in order. The first follows the last.
    ///   - colors: What to draw in other than the theme's colours.
    ///   - onEditingChanged: Called with true when the wheel starts to move and false once it is
    ///     still, whatever moved it.
    ///   - valueLabel: What VoiceOver says for a value: "12 hours" for 12. The number itself when
    ///     left out.
    init(
        _ title: LocalizedStringKey,
        selection: Binding<Int>,
        in range: ClosedRange<Int>,
        colors: ExpressiveScrollFieldColors = .init(),
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        valueLabel: @escaping (_ value: Int) -> Text = Self.number
    ) {
        self.init(
            Text(title), selection: selection, in: range, colors: colors, onEditingChanged: onEditingChanged,
            valueLabel: valueLabel
        )
    }

    /// A field of numbers, for a title made at run time.
    init(
        _ title: Text,
        selection: Binding<Int>,
        in range: ClosedRange<Int>,
        colors: ExpressiveScrollFieldColors = .init(),
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        valueLabel: @escaping (_ value: Int) -> Text = Self.number
    ) {
        self.init(
            title, selection: selection, in: range, colors: colors, onEditingChanged: onEditingChanged,
            item: { value, isSelected in
                ExpressiveScrollFieldItem(
                    Text(value, format: .number.grouping(.never).precision(.integerLength(2...))),
                    isSelected: isSelected
                )
            },
            valueLabel: valueLabel
        )
    }
}

/// One value in an ``ExpressiveScrollField``, drawn the way the field draws numbers.
/// `ScrollFieldDefaults.Item`.
///
/// It is `displayMedium` in the field's quieter colour until it reaches the middle, where it grows to
/// `displayLarge`.
public struct ExpressiveScrollFieldItem: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveTypography) private var typography
    @Environment(\.expressiveScrollFieldColors) private var colors
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .largeTitle) private var scale = 1.0

    private let text: Text
    private let isSelected: Bool

    public init(_ text: Text, isSelected: Bool) {
        self.text = text
        self.isSelected = isSelected
    }

    public var body: some View {
        text
            .modifier(
                GrowingText(
                    amount: isSelected ? 1 : 0,
                    small: typography.displayMedium,
                    // Compose names the emphasised style. Its default theme gives that the same
                    // weight as the plain one, so the phone shows this.
                    large: typography.displayLarge,
                    scale: scale
                )
            )
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(colors.content(in: theme, isSelected: isSelected, isEnabled: isEnabled))
            // The colour is on the spatial spring too, as in Compose.
            .animation(motion.fastSpatial, value: isSelected)
    }
}

/// `lerp` between two text styles.
private struct GrowingText: ViewModifier, Animatable {
    var amount: CGFloat
    let small: ExpressiveTextStyle
    let large: ExpressiveTextStyle
    let scale: CGFloat

    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        // The spring overshoots, and the text does not.
        let fraction = min(max(amount, 0), 1)
        var style = fraction < 0.5 ? small : large
        style.size = small.size + (large.size - small.size) * fraction
        style.tracking = small.tracking + (large.tracking - small.tracking) * fraction
        return content
            .font(style.font(scale: scale))
            .tracking(style.fontName == nil ? 0 : style.tracking * scale)
    }
}

private struct ExpressiveScrollFieldColorsKey: EnvironmentKey {
    static let defaultValue = ExpressiveScrollFieldColors()
}

private extension EnvironmentValues {
    var expressiveScrollFieldColors: ExpressiveScrollFieldColors {
        get { self[ExpressiveScrollFieldColorsKey.self] }
        set { self[ExpressiveScrollFieldColorsKey.self] = newValue }
    }
}
