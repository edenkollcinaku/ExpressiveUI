import SwiftUI

/// One segment of an ``ExpressiveConnectedButtonGroup``.
public struct ExpressiveConnectedButtonGroupOption<Value: Hashable>: Identifiable {
    public var id: Value { value }
    public var value: Value
    public var label: LocalizedStringKey
    public var systemImage: String?
    /// Shown in place of `systemImage` while the segment is selected. The filled version of it, usually.
    public var selectedSystemImage: String?
    /// Whether the label is drawn beside the icon. It is read out either way.
    public var showsLabel: Bool
    public var isEnabled: Bool

    var slots = ExpressiveGroupLabel.Slots()

    public init(
        value: Value,
        label: LocalizedStringKey,
        systemImage: String? = nil,
        selectedSystemImage: String? = nil,
        showsLabel: Bool = true,
        isEnabled: Bool = true
    ) {
        self.value = value
        self.label = label
        self.systemImage = systemImage
        self.selectedSystemImage = selectedSystemImage
        self.showsLabel = showsLabel
        self.isEnabled = isEnabled
    }

    /// Draws `content` where the label goes. For text that is not a localised key.
    public func labelContent<Content: View>(
        @ViewBuilder _ content: () -> Content
    ) -> ExpressiveConnectedButtonGroupOption {
        var option = self
        option.slots.label = AnyView(content())
        return option
    }

    /// Draws `content` where the icon goes.
    public func iconContent<Content: View>(
        @ViewBuilder _ content: () -> Content
    ) -> ExpressiveConnectedButtonGroupOption {
        var option = self
        option.slots.icon = AnyView(content())
        return option
    }
}

/// How the segments of an ``ExpressiveConnectedButtonGroup`` share the space they are given.
public enum ExpressiveConnectedButtonGroupArrangement: Sendable {
    /// One row across the whole width, in equal parts.
    case equalWidths
    /// Every segment as wide as its label, going on to another line when there is no more room.
    case wrapping
    /// One under another, all as wide as the widest.
    case vertical
}

/// Material 3's connected button group: segments 2pt apart whose corners are full where the group
/// meets the outside and barely round where one segment meets the next.
///
/// Single selection:
///
/// ```swift
/// ExpressiveConnectedButtonGroup(selection: $range, options: [
///     .init(value: .day, label: "Day"),
///     .init(value: .week, label: "Week"),
///     .init(value: .month, label: "Month")
/// ])
/// ```
///
/// Multiple selection. Pass a `Set` instead, and segments toggle independently:
///
/// ```swift
/// ExpressiveConnectedButtonGroup(selection: $formats, options: options)
/// ```
///
/// Three things tell it from a generic segmented control:
///
/// - the inner corners are 8pt, tightening to 4pt while a segment is pressed;
/// - a selected segment is a pill on *both* sides: it is the one being read, not part of a run;
/// - pressing a segment widens it, and the ones beside it give up the space.
public struct ExpressiveConnectedButtonGroup<Value: Hashable>: View {
    @Environment(\.expressiveMinimumInteractiveSize) private var minimumInteractiveSize
    @StateObject private var presses = ExpressiveButtonGroupPresses()

    /// `ConnectedButtonGroupSmallTokens.BetweenSpace`.
    private let spacing: CGFloat = 2

    private let arrangement: ExpressiveConnectedButtonGroupArrangement
    private let variant: ExpressiveToggleButtonStyle.Variant
    private let size: ExpressiveToggleButtonStyle.Size
    private let colors: ExpressiveToggleButtonColors
    private let expandedRatio: CGFloat
    private let options: [ExpressiveConnectedButtonGroupOption<Value>]
    private let selection: ExpressiveGroupSelection<Value>

    /// One choice out of the set.
    ///
    /// - Parameters:
    ///   - arrangement: How the segments share the space.
    ///   - variant: How much weight the segments carry.
    ///   - size: Their height, and everything that goes with it but the inner corners, which Compose has
    ///     one set of.
    ///   - colors: Replaces some or all of the variant's colours.
    ///   - expandedRatio: How much of its own width a segment gains while it is pressed, in a row of
    ///     equal parts. 0 for a row that stands still, as Google's samples have it.
    public init(
        selection: Binding<Value>,
        arrangement: ExpressiveConnectedButtonGroupArrangement = .equalWidths,
        variant: ExpressiveToggleButtonStyle.Variant = .filled,
        size: ExpressiveToggleButtonStyle.Size = .small,
        colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors(),
        expandedRatio: CGFloat = 0.15,
        options: [ExpressiveConnectedButtonGroupOption<Value>]
    ) {
        self.selection = .single(selection)
        self.arrangement = arrangement
        self.variant = variant
        self.size = size
        self.colors = colors
        self.expandedRatio = expandedRatio
        self.options = options
    }

    /// Any number of choices, including none.
    public init(
        selection: Binding<Set<Value>>,
        arrangement: ExpressiveConnectedButtonGroupArrangement = .equalWidths,
        variant: ExpressiveToggleButtonStyle.Variant = .filled,
        size: ExpressiveToggleButtonStyle.Size = .small,
        colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors(),
        expandedRatio: CGFloat = 0.15,
        options: [ExpressiveConnectedButtonGroupOption<Value>]
    ) {
        self.selection = .multiple(selection)
        self.arrangement = arrangement
        self.variant = variant
        self.size = size
        self.colors = colors
        self.expandedRatio = expandedRatio
        self.options = options
    }

    public var body: some View {
        group.accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var group: some View {
        switch arrangement {
        case .equalWidths:
            ExpressiveButtonGroupRow(
                presses: presses, count: options.count, spacing: spacing, ratio: expandedRatio, alignment: .center
            ) {
                ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                    cell(option, at: index)
                        // The most a segment gives up is the padding after its label, which is less
                        // here than in a standard group.
                        .layoutValue(
                            key: ExpressiveButtonGroupCell.Traits.self,
                            value: .init(weight: 1, limit: size.contentPadding.trailing)
                        )
                }
                // The row's overflow indicator. Segments that share the width always fit, and a control
                // that hid a choice in a menu would not be one.
                Color.clear.frame(width: 0, height: 0)
            }
        case .wrapping:
            ExpressiveWrappingRow(spacing: spacing) {
                ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                    segment(option, at: index)
                }
            }
        case .vertical:
            ExpressiveConnectedColumn(
                spacing: spacing, minimumHeight: minimumInteractiveSize, widths: presses.widths
            ) {
                ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                    cell(option, at: index)
                        // The segments are closer together than 48pt, so the column keeps the space
                        // around them, and each reaches a little way into its neighbours.
                        .expressiveMinimumInteractiveSize(0)
                }
            }
        }
    }

    /// A segment that is as wide as the group says.
    private func cell(_ option: ExpressiveConnectedButtonGroupOption<Value>, at index: Int) -> some View {
        segment(option, at: index)
            .expressiveButtonGroupCell(
                ExpressiveButtonGroupCell(presses: presses, index: index, minimumWidth: minimumInteractiveSize)
            )
    }

    private func segment(_ option: ExpressiveConnectedButtonGroupOption<Value>, at index: Int) -> some View {
        let isSelected = selection.contains(option.value)
        let label = ExpressiveGroupLabel(
            label: option.label,
            systemImage: isSelected ? option.selectedSystemImage ?? option.systemImage : option.systemImage,
            slots: option.slots,
            showsLabel: option.showsLabel,
            iconSize: size.iconSize
        )
        let style = ExpressiveToggleButtonStyle(variant, size: size, shape: shape(at: index), colors: colors)
        return ExpressiveGroupChoice(selection: selection, value: option.value) {
            label
        } draw: { label, isPressed in
            ExpressiveToggleButtonStyle.Container(style: style, label: label, isOn: isSelected, isPressed: isPressed)
                .expressiveTouchHeight(arrangement == .vertical ? minimumInteractiveSize : 0)
        }
        .disabled(!option.isEnabled)
    }

    private func shape(at index: Int) -> ExpressiveButtonShape {
        let (first, last) = (index == 0, index == options.count - 1)
        let limit = size.roundCornerLimit
        if first && last { return .connected(maximumRadius: limit) }
        if arrangement == .vertical {
            // `VerticalButtonGroupSample`, which is all there is to go by: every corner is 8 while a
            // segment is pressed, the outer ones too.
            return .connected(
                topLeading: first, topTrailing: first, bottomLeading: last, bottomTrailing: last,
                pressed: ExpressiveCornerShape(8), maximumRadius: limit
            )
        }
        return .connected(
            topLeading: first, topTrailing: last, bottomLeading: first, bottomTrailing: last, maximumRadius: limit
        )
    }
}

public extension ExpressiveButtonShape {
    /// The first button of a connected row. `ButtonGroupDefaults.connectedLeadingButtonShapes`.
    ///
    /// These three are for connected buttons that you lay out yourself:
    ///
    /// ```swift
    /// Toggle("Bold", isOn: $bold)
    ///     .toggleStyle(.expressiveButton(.filled, shape: .connectedLeading))
    /// ```
    static let connectedLeading = connected(topTrailing: false, bottomTrailing: false)
    /// One in between. `connectedMiddleButtonShapes`.
    static let connectedMiddle = connected(
        topLeading: false, topTrailing: false, bottomLeading: false, bottomTrailing: false
    )
    /// The last one. `connectedTrailingButtonShapes`.
    static let connectedTrailing = connected(topLeading: false, bottomLeading: false)
}

extension ExpressiveButtonShape {
    /// The corners of a connected button, full where they are on the outside of the group.
    static func connected(
        topLeading: Bool = true, topTrailing: Bool = true, bottomLeading: Bool = true, bottomTrailing: Bool = true,
        pressed: ExpressiveCornerShape? = nil, maximumRadius: CGFloat = .infinity
    ) -> ExpressiveButtonShape {
        func corners(inner: ExpressiveCorner) -> ExpressiveCornerShape {
            // `CornerFull` is `CornerSize(100)`: a hundred per cent of the shorter side, not half of it.
            // It only shows where one full corner is above a small one, as at the top of a column. The
            // two are scaled down together there, and the full one keeps more of its size.
            func corner(_ isOuter: Bool) -> ExpressiveCorner { isOuter ? .fraction(1) : inner }
            var shape = ExpressiveCornerShape(
                topLeading: corner(topLeading), topTrailing: corner(topTrailing),
                bottomLeading: corner(bottomLeading), bottomTrailing: corner(bottomTrailing)
            )
            shape.maximumRadius = maximumRadius
            return shape
        }
        var full = ExpressiveCornerShape(.full)
        full.maximumRadius = maximumRadius
        return .custom(
            // `InnerCornerCornerSize`, `PressedInnerCornerCornerSize` and
            // `SelectedInnerCornerCornerSizePercent`.
            corners(inner: 8), pressed: pressed ?? corners(inner: 4), checked: full
        )
    }
}

// MARK: - Choosing

/// One value, or any number of them.
enum ExpressiveGroupSelection<Value: Hashable> {
    case single(Binding<Value>)
    case multiple(Binding<Set<Value>>)

    func contains(_ value: Value) -> Bool {
        switch self {
        case let .single(selection): return selection.wrappedValue == value
        case let .multiple(selection): return selection.wrappedValue.contains(value)
        }
    }

    /// Whether `value` is one of any number of choices, for a toggle to change.
    func membership(of value: Value) -> Binding<Bool>? {
        guard case let .multiple(selection) = self else { return nil }
        return Binding {
            selection.wrappedValue.contains(value)
        } set: { isOn in
            if isOn { selection.wrappedValue.insert(value) } else { selection.wrappedValue.remove(value) }
        }
    }
}

/// A button that stands for one choice in a group. One of several is a button that is selected, which is
/// as near as iOS has to Compose's `Role.RadioButton`. One of any number is a toggle.
struct ExpressiveGroupChoice<Value: Hashable, Label: View, Content: View>: View {
    let selection: ExpressiveGroupSelection<Value>
    let value: Value
    @ViewBuilder let label: Label
    @ViewBuilder let draw: (AnyView, Bool) -> Content

    var body: some View {
        if let isOn = selection.membership(of: value) {
            Toggle(isOn: isOn) { label }
                .toggleStyle(Style(draw: draw))
        } else if case let .single(selected) = selection {
            Button(changingLabel: { selected.wrappedValue = value }) { label }
                .buttonStyle(ExpressivePressStyle { draw(AnyView($0), $1) })
                .accessibilityAddTraits(selected.wrappedValue == value ? .isSelected : [])
        }
    }

    private struct Style: ToggleStyle {
        let draw: (AnyView, Bool) -> Content

        func makeBody(configuration: Configuration) -> some View {
            ExpressiveTogglePress(configuration: configuration) { draw(AnyView($0), $1) }
        }
    }
}

extension View {
    /// Lets a finger reach this view over at least `height`, without taking up any more room. For
    /// controls that are closer together than Material's 48pt.
    func expressiveTouchHeight(_ height: CGFloat) -> some View {
        background { Color.clear.frame(minHeight: height).contentShape(Rectangle()) }
    }
}

// MARK: - Layouts

/// Views side by side at their own size, on as many lines as it takes. `FlowRow`.
struct ExpressiveWrappingRow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, in: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, in: proposal.width).frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(width: frame.width, height: nil)
            )
        }
    }

    private func arrange(_ subviews: Subviews, in available: CGFloat?) -> (frames: [CGRect], size: CGSize) {
        let limit = available ?? .infinity
        return Self.arrange(
            subviews.map { subview in
                let ideal = subview.sizeThatFits(.unspecified)
                guard ideal.width > limit else { return ideal }
                return subview.sizeThatFits(ProposedViewSize(width: limit, height: nil))
            },
            spacing: spacing, in: limit
        )
    }

    static func arrange(
        _ sizes: [CGSize], spacing: CGFloat, in available: CGFloat
    ) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var (x, y, line, width): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        for size in sizes {
            // A little short is rounding, not a lack of room.
            if x > 0 && x + size.width > available + 0.01 {
                y += line + spacing
                (x, line) = (0, 0)
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            line = max(line, size.height)
            width = max(width, x - spacing)
        }
        return (frames, CGSize(width: width, height: y + line))
    }
}

/// Segments one under another, all as wide as the widest.
private struct ExpressiveConnectedColumn: Layout {
    let spacing: CGFloat
    /// What the first and the last segment take up at the least. The rest is above the first and below
    /// the last.
    let minimumHeight: CGFloat
    let widths: ExpressiveButtonGroupWidths

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(of: subviews, in: proposal.width)
        let heights = heights(of: subviews, width: width)
        return CGSize(
            width: width,
            height: heights.reduce(0, +) + spacing * CGFloat(max(heights.count - 1, 0))
                + margin(heights.first) + margin(heights.last)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = width(of: subviews, in: proposal.width)
        let heights = heights(of: subviews, width: width)
        let all = Array(repeating: width, count: subviews.count)
        widths.place(all, atRest: all)
        var y = bounds.minY + margin(heights.first)
        for (subview, height) in zip(subviews, heights) {
            subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: width, height: nil))
            y += height + spacing
        }
    }

    private func width(of subviews: Subviews, in available: CGFloat?) -> CGFloat {
        min(subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0, available ?? .infinity)
    }

    private func heights(of subviews: Subviews, width: CGFloat) -> [CGFloat] {
        widths.measure(Array(repeating: width, count: subviews.count))
        return subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
    }

    private func margin(_ height: CGFloat?) -> CGFloat {
        height.map { max(minimumHeight - $0, 0) / 2 } ?? 0
    }
}
