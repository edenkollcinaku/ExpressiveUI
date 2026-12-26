import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Material 3's list item: a headline, with room for a line above it, more below it, and something
/// at either end. Compose's `ListItem` and `SegmentedListItem`.
///
/// ```swift
/// ExpressiveListItem("Inbox", supporting: "3 unread") { open(inbox) } leading: {
///     Image(systemName: "tray")
/// } trailing: {
///     Text("3")
/// }
/// ```
///
/// What an item answers to is decided by what it is given:
///
/// - nothing, and it is only drawn;
/// - an `action`, and it is a button;
/// - an `action` and `isSelected`, and it is one choice out of several, as a radio button is;
/// - an `isOn` binding, and it is a checkbox the size of the whole item.
///
/// The last two only draw the item as selected. An ``ExpressiveRadioButton`` or an
/// ``ExpressiveTriStateCheckbox`` to go with it belongs in the leading slot, with a nil `action`. Any
/// of those that can be pressed can also be held, with
/// ``SwiftUI/View/expressiveListItemLongPress(_:perform:)``.
///
/// ## Slots
///
/// A string is a `LocalizedStringKey`. Text made at run time goes in as a `Text`, and anything else
/// through the initialisers that take view builders. There a `Text` is still set on Material's line
/// and an `Image` still gets the 24pt box of an icon, also when an `if` chooses between two. Any
/// other view is given the slot's font and colour and is otherwise left alone, so a photograph or an
/// avatar brings its own frame. That goes for an `Image` with modifiers on it too: to give an icon
/// another colour, use ``SwiftUI/View/expressiveListItemColors(_:)`` on the item. A slot that turns
/// out empty takes no room.
///
/// ## In a list
///
/// Items are laid out edge to edge, so they go in a stack with no spacing, or 2pt apart in an
/// ``ExpressiveSegmentedList``. In SwiftUI's `List`, take the row's own insets, separator and
/// background away:
///
/// ```swift
/// List(messages) { message in
///     ExpressiveListItem(Text(message.subject)) { open(message) }
///         .listRowInsets(EdgeInsets())
///         .listRowSeparator(.hidden)
///         .listRowBackground(Color.clear)
/// }
/// .listStyle(.plain)
/// ```
public struct ExpressiveListItem<
    Headline: View, Overline: View, Supporting: View, Leading: View, Trailing: View
>: View {
    private enum Interaction {
        case none
        case action(() -> Void)
        case toggle(Binding<Bool>)
    }

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.expressiveListItemLongPress) private var longPress

    private let headline: Headline
    private let overline: Overline
    private let supporting: Supporting
    private let leading: Leading
    private let trailing: Trailing
    private let interaction: Interaction
    /// Nil for an item that is not one of a choice, which is not the same as one that was not chosen.
    private let isSelected: Bool?
    private let isDragged: Bool

    private init(
        interaction: Interaction, isSelected: Bool?, isDragged: Bool,
        headline: Headline, overline: Overline, supporting: Supporting, leading: Leading, trailing: Trailing
    ) {
        self.interaction = interaction
        self.isSelected = isSelected
        self.isDragged = isDragged
        self.headline = headline
        self.overline = overline
        self.supporting = supporting
        self.leading = leading
        self.trailing = trailing
    }

    /// An item of any views.
    ///
    /// - Parameters:
    ///   - isSelected: Whether this is the one chosen out of a list. Leave it nil for an item that is
    ///     not a choice.
    ///   - isDragged: Whether the item is being moved about its list. It is drawn raised, in
    ///     `tertiaryContainer`, and above its neighbours, whatever `zIndex` it has been given. Moving
    ///     it is the caller's part, as it is in Compose.
    ///   - action: What a tap does.
    ///   - headline: The item's main content.
    ///   - overline: A line above it.
    ///   - supporting: One or more lines below it.
    ///   - leading: An icon, an avatar, a radio button.
    ///   - trailing: An icon, a switch, a few characters of text. A control in here with an action of
    ///     its own keeps it. VoiceOver lists it among the item's actions, by its name, so give it one.
    public init(
        isSelected: Bool? = nil,
        isDragged: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder headline: () -> Headline,
        @ViewBuilder overline: () -> Overline = { EmptyView() },
        @ViewBuilder supporting: () -> Supporting = { EmptyView() },
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.init(
            interaction: action.map { .action($0) } ?? .none, isSelected: isSelected, isDragged: isDragged,
            headline: headline(), overline: overline(), supporting: supporting(),
            leading: leading(), trailing: trailing()
        )
    }

    /// An item of any views, which a tap turns on and off.
    public init(
        isOn: Binding<Bool>,
        isDragged: Bool = false,
        @ViewBuilder headline: () -> Headline,
        @ViewBuilder overline: () -> Overline = { EmptyView() },
        @ViewBuilder supporting: () -> Supporting = { EmptyView() },
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.init(
            interaction: .toggle(isOn), isSelected: isOn.wrappedValue, isDragged: isDragged,
            headline: headline(), overline: overline(), supporting: supporting(),
            leading: leading(), trailing: trailing()
        )
    }

    var isInteractive: Bool {
        if case .none = interaction { return false }
        return true
    }

    public var body: some View {
        item
            .expressiveMovesAsOne()
            // Outermost, or it would be the item's rank among nothing but itself.
            .modifier(ExpressiveListItemRank(isDragged: isDragged))
    }

    @ViewBuilder private var item: some View {
        switch interaction {
        case .none:
            slots
                .modifier(chrome(isInteractive: false, isPressed: false))
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isSelected == true ? .isSelected : [])

        case .action(let action):
            button(action)
                .accessibilityAddTraits(isSelected == true ? .isSelected : [])

        case .toggle(let isOn):
            button { isOn.wrappedValue.toggle() }
                .accessibilityRepresentation {
                    Toggle(isOn: isOn) { slots }
                        .disabled(!isEnabled)
                        .modifier(ExpressiveLongPressAction(longPress: longPress))
                }
        }
    }

    private func button(_ action: @escaping () -> Void) -> some View {
        ExpressiveListItemButton(action: action, onLongPress: longPress?.action, label: slots) { isPressed in
            chrome(isInteractive: true, isPressed: isPressed)
        }
        .modifier(ExpressiveLongPressAction(longPress: longPress))
    }

    private var slots: some View {
        ExpressiveListItemContent(
            state: ExpressiveListItemColorState(
                isEnabled: isEnabled, isSelected: isSelected ?? false, isDragged: isDragged
            ),
            headline: headline, overline: overline, supporting: supporting,
            leading: leading, trailing: trailing
        )
        .environment(\.expressiveIsReadAsOne, true)
    }

    private func chrome(isInteractive: Bool, isPressed: Bool) -> ExpressiveListItemChrome {
        ExpressiveListItemChrome(
            isInteractive: isInteractive, isPressed: isPressed,
            isSelected: isSelected ?? false, isDragged: isDragged
        )
    }
}

// MARK: - Shorthands

public extension ExpressiveListItem where Headline == Text, Overline == Text?, Supporting == Text? {
    /// An item with its text ready made. For the parameters see ``init(isSelected:isDragged:action:headline:overline:supporting:leading:trailing:)``.
    init(
        _ headline: Text,
        overline: Text? = nil,
        supporting: Text? = nil,
        isSelected: Bool? = nil,
        isDragged: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.init(
            isSelected: isSelected, isDragged: isDragged, action: action,
            headline: { headline }, overline: { overline }, supporting: { supporting },
            leading: leading, trailing: trailing
        )
    }

    /// An item with its text ready made, which a tap turns on and off.
    init(
        _ headline: Text,
        overline: Text? = nil,
        supporting: Text? = nil,
        isOn: Binding<Bool>,
        isDragged: Bool = false,
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.init(
            isOn: isOn, isDragged: isDragged,
            headline: { headline }, overline: { overline }, supporting: { supporting },
            leading: leading, trailing: trailing
        )
    }

    /// An item with localised text. For the parameters see ``init(isSelected:isDragged:action:headline:overline:supporting:leading:trailing:)``.
    init(
        _ headline: LocalizedStringKey,
        overline: LocalizedStringKey? = nil,
        supporting: LocalizedStringKey? = nil,
        isSelected: Bool? = nil,
        isDragged: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.init(
            Text(headline), overline: overline.map { Text($0) }, supporting: supporting.map { Text($0) },
            isSelected: isSelected, isDragged: isDragged, action: action,
            leading: leading, trailing: trailing
        )
    }

    /// An item with localised text, which a tap turns on and off.
    init(
        _ headline: LocalizedStringKey,
        overline: LocalizedStringKey? = nil,
        supporting: LocalizedStringKey? = nil,
        isOn: Binding<Bool>,
        isDragged: Bool = false,
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.init(
            Text(headline), overline: overline.map { Text($0) }, supporting: supporting.map { Text($0) },
            isOn: isOn, isDragged: isDragged,
            leading: leading, trailing: trailing
        )
    }
}

// An item with an action and nothing at its ends has initialisers of its own. Swift tries a lone
// trailing closure on the last parameter first, and an empty one would do for `trailing`.

public extension ExpressiveListItem
where Headline == Text, Overline == Text?, Supporting == Text?, Leading == EmptyView, Trailing == EmptyView {
    /// An item of text that can be tapped.
    init(
        _ headline: Text,
        overline: Text? = nil,
        supporting: Text? = nil,
        isSelected: Bool? = nil,
        isDragged: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(
            isSelected: isSelected, isDragged: isDragged, action: action,
            headline: { headline }, overline: { overline }, supporting: { supporting }
        )
    }

    /// An item of localised text that can be tapped.
    init(
        _ headline: LocalizedStringKey,
        overline: LocalizedStringKey? = nil,
        supporting: LocalizedStringKey? = nil,
        isSelected: Bool? = nil,
        isDragged: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(
            Text(headline), overline: overline.map { Text($0) }, supporting: supporting.map { Text($0) },
            isSelected: isSelected, isDragged: isDragged, action: action
        )
    }
}

// MARK: - The contents

private struct ExpressiveListItemContent<
    Headline: View, Overline: View, Supporting: View, Leading: View, Trailing: View
>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveListItemColors) private var colors
    @Environment(\.expressiveListItemLayout) private var layout
    @Environment(\.expressiveMinimumInteractiveSize) private var minimumSize

    let state: ExpressiveListItemColorState
    let headline: Headline
    let overline: Overline
    let supporting: Supporting
    let leading: Leading
    let trailing: Trailing

    var body: some View {
        let palette = colors.resolved(state, in: theme)

        ExpressiveListItemSlots(layout: layout) {
            // `ItemLeadingAvatarLabelFont`. The item before Expressive leaves it at the body's own.
            end(
                leading, layout.isBaseline ? \.bodyLarge : \.titleMedium, palette.leading,
                padding: layout.contentPadding.leading
            )
            text(overline, \.labelSmall, palette.overline)
            text(headline, \.bodyLarge, palette.headline)
            text(supporting, \.bodyMedium, palette.supporting)
            end(trailing, \.labelSmall, palette.trailing, padding: layout.contentPadding.trailing)
        }
        // A button centres the lines of its label.
        .multilineTextAlignment(.leading)
    }

    // Each slot is one stack, so that the layout finds five of them whatever is inside, and an empty
    // one measures nothing.

    private func end<Slot: View>(
        _ slot: Slot, _ role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>, _ color: Color,
        padding: CGFloat
    ) -> some View {
        HStack { ExpressiveListItemSlot(content: slot, role: role) }
            .modifier(ExpressiveListItemPaint(color: color, state: state))
            .environment(
                \.expressiveMinimumInteractiveSize,
                layout.minimumInteractiveSize(minimumSize, beside: padding)
            )
            .environment(\.expressiveTouchTargetSize, minimumSize)
    }

    private func text<Slot: View>(
        _ slot: Slot, _ role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>, _ color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) { ExpressiveListItemSlot(content: slot, role: role) }
            .modifier(ExpressiveListItemPaint(color: color, state: state))
    }
}

/// The colour of a slot, for the text and icons in it and for the controls that follow their surroundings.
///
/// It is all that is animated. An icon that becomes another one when the item is selected does so at
/// once, as it does in Compose. Before iOS 17 it fades along with the colour.
private struct ExpressiveListItemPaint: ViewModifier {
    @Environment(\.self) private var environment
    @Environment(\.expressiveMotion) private var motion

    let color: Color
    let state: ExpressiveListItemColorState

    func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            // Inside this closure `$0` has whatever animation there was outside it.
            content.transaction { _ in } body: {
                $0.modifier(Step(color: color.resolve(in: environment)))
                    .animation(motion.defaultEffects, value: state)
            }
        } else {
            content
                .expressiveContentColor(color)
                .animation(motion.defaultEffects, value: state)
        }
    }

    /// The colour on one frame. Text would take a new colour with its own animation, which it has none
    /// of here, so it is given every step on the way.
    @available(iOS 17.0, macOS 14.0, *)
    private struct Step: ViewModifier, Animatable {
        var color: Color.Resolved

        var animatableData: Color.Resolved.AnimatableData {
            get { color.animatableData }
            set { color.animatableData = newValue }
        }

        func body(content: Content) -> some View {
            content.expressiveContentColor(Color(color))
        }
    }
}

/// What the caller put in a slot, in the slot's type. What is recognisably a line of text or an icon
/// is measured as Android measures one; what is not could be anything, so its box is its own.
private struct ExpressiveListItemSlot<Content: View>: View {
    let content: Content
    let role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>

    var body: some View {
        if Content.self is ExpressiveLineOfText.Type {
            content.expressiveTextStyle(role)
        } else if Content.self is ExpressiveIcon.Type {
            content.expressiveIconSize(24)
        } else {
            content.expressiveFont(role)
        }
    }
}

private protocol ExpressiveLineOfText {}
extension Text: ExpressiveLineOfText {}
extension Optional: ExpressiveLineOfText where Wrapped: ExpressiveLineOfText {}
extension _ConditionalContent: ExpressiveLineOfText
where TrueContent: ExpressiveLineOfText, FalseContent: ExpressiveLineOfText {}

private protocol ExpressiveIcon {}
extension Image: ExpressiveIcon {}
extension Optional: ExpressiveIcon where Wrapped: ExpressiveIcon {}
extension _ConditionalContent: ExpressiveIcon
where TrueContent: ExpressiveIcon, FalseContent: ExpressiveIcon {}

// MARK: - The container

/// Everything around the contents: the container, its shape and shadow, and the state layer.
private struct ExpressiveListItemChrome: ViewModifier {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveListItemColors) private var colors
    @Environment(\.expressiveListItemShapes) private var shapes
    @Environment(\.expressiveListItemLayout) private var layout
    @Environment(\.expressiveListItemElevation) private var elevation
    @Environment(\.expressiveListEnds) private var listEnds
    @Environment(\.expressiveTonalElevation) private var tonalElevation
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused

    let isInteractive: Bool
    let isPressed: Bool
    let isSelected: Bool
    let isDragged: Bool

    @State private var isHovered = false
    /// This item among the others of its list.
    @Namespace private var id

    private var segment: ExpressiveListSegment? {
        listEnds.map { ExpressiveListSegment(isFirst: $0.first == id, isLast: $0.last == id) }
    }

    private var shape: ExpressiveCornerShape {
        var shapes = shapes
        if layout.isBaseline, shapes.resting == nil {
            // `ItemContainerShape`.
            shapes.resting = ExpressiveCornerShape(.none)
        }
        return shapes.resolved(shapeState, corners: corners, segment: segment)
    }

    private var shapeState: ExpressiveListItemShapeState {
        ExpressiveListItemShapeState(
            isPressed: isPressed && isEnabled,
            isDragged: isDragged,
            isSelected: isSelected,
            isFocused: isFocused && isInteractive && isEnabled,
            isHovered: isHovered && isInteractive && isEnabled
        )
    }

    func body(content: Content) -> some View {
        let colorState = ExpressiveListItemColorState(
            isEnabled: isEnabled, isSelected: isSelected, isDragged: isDragged
        )
        let palette = colors.resolved(colorState, in: theme)
        let shape = shape

        content
            .expressiveStateLayer(
                palette.headline, in: shape,
                isPressed: isPressed, isDragged: isDragged,
                isEnabled: isEnabled && (isInteractive || isDragged)
            )
            // The morph runs in a mask and in a background, never around the contents, which would
            // otherwise be laid out with its bounce whenever they change along with a press.
            .mask { shape.animation(motion.fastSpatial, value: shapeState) }
            .background {
                shape
                    // Only an item that cannot be tapped is a `Surface`.
                    .fill(isInteractive ? palette.container : theme.tinted(palette.container, at: tonalElevation))
                    .animation(motion.defaultEffects, value: colorState)
                    .expressiveElevation(isDragged ? elevation.dragged : elevation.resting)
                    .animation(motion.fastSpatial, value: shapeState)
            }
            .onHover { isHovered = $0 }
            .anchorPreference(key: ExpressiveListItemsKey.self, value: .bounds) {
                [ExpressiveListPlace(id: id, path: [.bounds($0)])]
            }
    }
}

/// Raises a dragged item above the others, as Compose does with `zIndex` for as long as it casts a
/// shadow: an item put back stays on top until its shadow has gone.
private struct ExpressiveListItemRank: ViewModifier {
    @Environment(\.expressiveMotion) private var motion
    private let isDragged: Bool
    /// The shadow on its way out. Animated in an update of its own, because an animation on the item
    /// would be one for whatever else changes when it is put back.
    @State private var shadow: Double

    init(isDragged: Bool) {
        self.isDragged = isDragged
        _shadow = State(initialValue: isDragged ? 1 : 0)
    }

    func body(content: Content) -> some View {
        content
            .modifier(Rank(shadow: isDragged ? 1 : shadow))
            .onChange(of: isDragged) { isDragged in
                if isDragged { shadow = 1 } else { withAnimation(motion.fastSpatial) { shadow = 0 } }
            }
    }

    private struct Rank: ViewModifier, Animatable {
        var shadow: Double
        var animatableData: Double {
            get { shadow }
            set { shadow = newValue }
        }

        func body(content: Content) -> some View {
            content.zIndex(shadow > 0 ? 1 : 0)
        }
    }
}

// MARK: - Pressing

/// The button an item is, which can also be held.
///
/// The hold is timed from the button's own press, so everything that ends a press ends it too: a
/// finger that slides off, a scroll that takes over.
private struct ExpressiveListItemButton<Label: View, Chrome: ViewModifier>: View {
    let action: () -> Void
    let onLongPress: (() -> Void)?
    let label: Label
    let chrome: (Bool) -> Chrome

    /// `ViewConfiguration.getLongPressTimeout()`.
    private static var timeout: UInt64 { 400_000_000 }

    @Environment(\.isEnabled) private var isEnabled
    /// Whether this press has already been answered as a long one.
    @State private var wasHeld = false

    var body: some View {
        Button(changingLabel: { if !wasHeld { action() } }) { label }
        .buttonStyle(
            ExpressivePressStyle { label, isPressed in
                label
                    .modifier(chrome(isPressed))
                    .expressiveInteractiveSize()
                    .task(id: isPressed && isEnabled) { await hold(isPressed && isEnabled) }
            }
        )
    }

    private func hold(_ isPressed: Bool) async {
        wasHeld = false
        guard let onLongPress, isPressed else { return }
        try? await Task.sleep(nanoseconds: Self.timeout)
        guard !Task.isCancelled else { return }
        wasHeld = true
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
        onLongPress()
    }
}

/// Offers a long press to somebody who cannot hold.
private struct ExpressiveLongPressAction: ViewModifier {
    let longPress: ExpressiveListItemLongPress?

    @ViewBuilder func body(content: Content) -> some View {
        if let longPress {
            content.accessibilityAction(named: Text(longPress.label), longPress.action)
        } else {
            content
        }
    }
}
