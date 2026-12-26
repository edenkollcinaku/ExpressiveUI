import SwiftUI

// The circle, the dot and the way it grows are ported from androidx.compose.material3's RadioButton.kt
// (Apache 2.0).

/// Material 3's radio button.
///
/// ```swift
/// ExpressiveRadioButton("Calls", isSelected: filter == .calls) { filter = .calls }
/// ```
///
/// A set of them is an ``ExpressiveRadioGroup``, which keeps the selection and lays out the rows.
/// This is for a layout of your own.
///
/// With no action it only shows whether it is selected, and takes no more room than the circle. Use
/// that inside a `Button` of your own, which then reads as the one selected.
public struct ExpressiveRadioButton<Label: View>: View {
    private let isSelected: Bool
    private let colors: ExpressiveRadioButtonColors
    private let action: (() -> Void)?
    private let label: Label

    /// - Parameters:
    ///   - action: What a tap does. It is called for a button already selected too, as in Compose.
    ///   - label: What goes after the circle. It is part of the button.
    public init(
        isSelected: Bool,
        colors: ExpressiveRadioButtonColors = ExpressiveRadioButtonColors(),
        action: (() -> Void)?,
        @ViewBuilder label: () -> Label
    ) {
        self.isSelected = isSelected
        self.colors = colors
        self.action = action
        self.label = label()
    }

    public var body: some View {
        ExpressiveSelectionControl(action: action, ringShape: Circle()) {
            ExpressiveRadioMark(isSelected: isSelected, colors: colors)
        } label: {
            label
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public extension ExpressiveRadioButton where Label == EmptyView {
    /// Without a label. Give it an `accessibilityLabel`.
    init(
        isSelected: Bool,
        colors: ExpressiveRadioButtonColors = ExpressiveRadioButtonColors(),
        action: (() -> Void)?
    ) {
        self.init(isSelected: isSelected, colors: colors, action: action, label: { EmptyView() })
    }
}

public extension ExpressiveRadioButton where Label == Text {
    init(
        _ title: LocalizedStringKey,
        isSelected: Bool,
        colors: ExpressiveRadioButtonColors = ExpressiveRadioButtonColors(),
        action: (() -> Void)?
    ) {
        self.init(isSelected: isSelected, colors: colors, action: action, label: { Text(title) })
    }
}

/// The colours of a radio button, circle and dot alike. Compose's `RadioButtonColors`: whatever is
/// nil comes from the theme.
public struct ExpressiveRadioButtonColors: Equatable, Sendable {
    public var selected: Color?
    public var unselected: Color?
    public var disabledSelected: Color?
    public var disabledUnselected: Color?

    public init(
        selected: Color? = nil,
        unselected: Color? = nil,
        disabledSelected: Color? = nil,
        disabledUnselected: Color? = nil
    ) {
        self.selected = selected
        self.unselected = unselected
        self.disabledSelected = disabledSelected
        self.disabledUnselected = disabledUnselected
    }

    func color(isSelected: Bool, isEnabled: Bool, theme: ExpressiveColors) -> Color {
        guard isEnabled else {
            return (isSelected ? disabledSelected : disabledUnselected)
                ?? theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
        }
        return isSelected ? selected ?? theme.primary : unselected ?? theme.onSurfaceVariant
    }
}

// MARK: - A group of them

/// One row of an ``ExpressiveRadioGroup``.
public struct ExpressiveRadioOption<Value: Hashable>: Identifiable {
    public var id: Value { value }
    public var value: Value
    public var label: LocalizedStringKey
    public var isEnabled: Bool

    public init(value: Value, label: LocalizedStringKey, isEnabled: Bool = true) {
        self.value = value
        self.label = label
        self.isEnabled = isEnabled
    }
}

/// One choice out of a list, laid out as Google's `RadioGroupSample` lays it out: rows 56pt high and
/// as wide as there is room for, each of them pressed as a whole.
///
/// ```swift
/// ExpressiveRadioGroup(selection: $filter, options: [
///     .init(value: .calls, label: "Calls"),
///     .init(value: .missed, label: "Missed"),
///     .init(value: .friends, label: "Friends")
/// ])
/// ```
///
/// Bind it to an optional to start with nothing chosen. Rows with more in them than a line of text
/// are built from the values themselves:
///
/// ```swift
/// ExpressiveRadioGroup(selection: $account, values: accounts) { account in
///     VStack(alignment: .leading) {
///         Text(account.name)
///         Text(account.address).expressiveFont(\.bodyMedium)
///     }
/// }
/// ```
///
/// A screen reader finds the rows inside one container. Name it with `accessibilityLabel`.
public struct ExpressiveRadioGroup<Value: Hashable, Label: View>: View {
    private struct Row: Identifiable {
        let id: Value
        let isEnabled: Bool
        let label: Label
    }

    @Binding private var selection: Value
    private let rows: [Row]
    private let colors: ExpressiveRadioButtonColors

    /// - Parameter isEnabled: Whether a value can be chosen. Every one, unless you say otherwise.
    public init(
        selection: Binding<Value>,
        values: [Value],
        colors: ExpressiveRadioButtonColors = ExpressiveRadioButtonColors(),
        isEnabled: (Value) -> Bool = { _ in true },
        @ViewBuilder label: (Value) -> Label
    ) {
        _selection = selection
        rows = values.map { Row(id: $0, isEnabled: isEnabled($0), label: label($0)) }
        self.colors = colors
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                Button {
                    selection = row.id
                } label: {
                    ExpressiveRadioButton(isSelected: selection == row.id, colors: colors, action: nil) {
                        row.label
                    }
                }
                .buttonStyle(RowStyle())
                .disabled(!row.isEnabled)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// `selectable` with the theme's own indication: the whole row ripples, not just the circle.
    private struct RowStyle: ButtonStyle {
        @Environment(\.expressiveContentColor) private var contentColor
        @Environment(\.isEnabled) private var isEnabled

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 56)
                .contentShape(Rectangle())
                .expressiveStateLayer(
                    contentColor, in: Rectangle(), isPressed: configuration.isPressed, isEnabled: isEnabled
                )
        }
    }
}

public extension ExpressiveRadioGroup where Label == Text {
    init(
        selection: Binding<Value>,
        options: [ExpressiveRadioOption<Value>],
        colors: ExpressiveRadioButtonColors = ExpressiveRadioButtonColors()
    ) {
        _selection = selection
        rows = options.map { Row(id: $0.value, isEnabled: $0.isEnabled, label: Text($0.label)) }
        self.colors = colors
    }
}

// MARK: - Drawing

/// The circle and the dot in it, 20pt square: `RadioButtonImpl`.
struct ExpressiveRadioMark: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled

    let isSelected: Bool
    var colors = ExpressiveRadioButtonColors()

    var body: some View {
        let color = colors.color(isSelected: isSelected, isEnabled: isEnabled, theme: theme)
        // Nothing fades between enabled and disabled, or while disabled. The dot still grows.
        let fade = isEnabled ? motion.defaultEffects : nil
        ZStack {
            Circle()
                .strokeBorder(color, lineWidth: ExpressiveSelectionMetrics.strokeWidth)
                .animation(nil, value: isEnabled)
                .animation(fade, value: isSelected)
            // A clip rather than a filled dot, because its size and its colour are on two springs.
            Rectangle()
                .fill(color)
                .animation(nil, value: isEnabled)
                .animation(fade, value: isSelected)
                .clipShape(ExpressiveRadioDot(radius: isSelected ? ExpressiveRadioDot.selectedRadius : 0))
                .animation(motion.fastSpatial, value: isSelected)
        }
    }
}

/// The dot. Its radius is the animated one less half a stroke, as `drawCircle` is asked for it: 5 in
/// a 20pt circle at rest, and nothing at all for the first point of growth.
struct ExpressiveRadioDot: Shape {
    /// Half of `RadioButtonDotSize`.
    static let selectedRadius: CGFloat = 6

    var radius: CGFloat

    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let drawn = radius - ExpressiveSelectionMetrics.strokeWidth / 2
        guard drawn > 0 else { return Path() }
        return Path(ellipseIn: CGRect(x: rect.midX - drawn, y: rect.midY - drawn, width: drawn * 2, height: drawn * 2))
    }
}
