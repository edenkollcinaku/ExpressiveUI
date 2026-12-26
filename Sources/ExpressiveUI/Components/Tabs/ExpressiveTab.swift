import SwiftUI

/// How a tab arranges its icon and its text.
public enum ExpressiveTabLabelLayout: Equatable, Sendable {
    /// The icon above the text, in a tab 72pt tall.
    case stacked
    /// The icon in front of the text, in a tab 48pt tall. Compose's `LeadingIconTab`.
    case leadingIcon
    /// The icon alone. The title is still what VoiceOver says.
    case iconOnly
}

/// One tab in an ``ExpressiveTabRow``.
///
/// ```swift
/// ExpressiveTab("Flights", value: Trip.flights)
/// ExpressiveTab("Flights", systemImage: "airplane", value: Trip.flights)
/// ExpressiveTab("Flights", systemImage: "airplane", value: Trip.flights, layout: .leadingIcon)
/// ```
///
/// It is a button, so `.disabled(true)` stops it. Compose has no look of its own for a disabled tab,
/// and nor has this: it keeps its colours and stops answering.
public struct ExpressiveTab: View {
    private enum Content {
        case label(text: AnyView?, icon: AnyView?, isLeading: Bool)
        case custom(AnyView)
    }

    @Environment(\.expressiveTabRow) private var row
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled

    private let value: AnyHashable
    private let content: Content
    /// What VoiceOver says when the text is not drawn.
    private let spokenTitle: Text?
    private var selectedContentColor: Color?
    private var unselectedContentColor: Color?

    /// A tab with text and nothing else.
    public init<Value: Hashable>(_ title: LocalizedStringKey, value: Value) {
        self.init(Text(title), value: value)
    }

    /// A tab with text and nothing else, for a title made at run time.
    public init<Value: Hashable>(_ title: Text, value: Value) {
        self.value = AnyHashable(value)
        content = .label(text: AnyView(title.expressiveTextStyle(\.titleSmall)), icon: nil, isLeading: false)
        spokenTitle = nil
    }

    /// A tab with an SF Symbol.
    ///
    /// - Parameters:
    ///   - title: The text, or what VoiceOver says for it when `layout` is `iconOnly`.
    ///   - systemImage: The symbol's name.
    ///   - selectedSystemImage: The symbol to draw while the tab is selected, usually the filled
    ///     one. Nil keeps the same.
    ///   - value: What the row's selection becomes.
    ///   - layout: Where the icon goes.
    public init<Value: Hashable>(
        _ title: LocalizedStringKey,
        systemImage: String,
        selectedSystemImage: String? = nil,
        value: Value,
        layout: ExpressiveTabLabelLayout = .stacked
    ) {
        self.init(
            Text(title), systemImage: systemImage, selectedSystemImage: selectedSystemImage,
            value: value, layout: layout
        )
    }

    /// A tab with an SF Symbol, for a title made at run time.
    public init<Value: Hashable>(
        _ title: Text,
        systemImage: String,
        selectedSystemImage: String? = nil,
        value: Value,
        layout: ExpressiveTabLabelLayout = .stacked
    ) {
        self.init(
            value: value, layout: layout, spokenTitle: layout == .iconOnly ? title : nil,
            text: layout == .iconOnly ? nil : AnyView(title.expressiveTextStyle(\.titleSmall)),
            icon: AnyView(
                TabSymbol(name: systemImage, selectedName: selectedSystemImage, value: AnyHashable(value))
            )
        )
    }

    /// A tab with a view of your own in either slot, which is where a badge goes.
    ///
    /// ```swift
    /// ExpressiveTab(value: Folder.inbox) {
    ///     Text("Inbox")
    /// } icon: {
    ///     Image(systemName: "tray")
    ///         .overlay(alignment: .topTrailing) { UnreadDot() }
    /// }
    /// ```
    ///
    /// An `Image` in the icon slot is drawn at Material's 24pt. With `layout` as `iconOnly` the text
    /// is not drawn and is only what VoiceOver reads.
    public init<Value: Hashable, Title: View, Icon: View>(
        value: Value,
        layout: ExpressiveTabLabelLayout = .stacked,
        @ViewBuilder text: () -> Title,
        @ViewBuilder icon: () -> Icon
    ) {
        let text = text()
        let icon = ZStack { icon() }.expressiveIconSize(ExpressiveTabMetrics.iconSize)
        let isIconOnly = layout == .iconOnly
        self.init(
            value: value, layout: layout, spokenTitle: nil,
            text: isIconOnly ? nil : AnyView(ZStack { text }.expressiveSlotTextStyle(\.titleSmall)),
            icon: isIconOnly ? AnyView(icon.accessibilityRepresentation { text }) : AnyView(icon)
        )
    }

    /// A tab that is all yours. It gets the ripple, the colours and the semantics, and neither the
    /// text style, the padding nor the height. Compose's generic `Tab`.
    public init<Value: Hashable, Custom: View>(value: Value, @ViewBuilder content: () -> Custom) {
        self.value = AnyHashable(value)
        self.content = .custom(AnyView(VStack(spacing: 0) { content() }))
        spokenTitle = nil
    }

    private init<Value: Hashable>(
        value: Value, layout: ExpressiveTabLabelLayout, spokenTitle: Text?, text: AnyView?, icon: AnyView
    ) {
        self.value = AnyHashable(value)
        self.spokenTitle = spokenTitle
        content = .label(text: text, icon: icon, isLeading: layout == .leadingIcon)
    }

    /// Colours this tab apart from the rest of its row. Compose's `selectedContentColor` and
    /// `unselectedContentColor`.
    ///
    /// - Parameters:
    ///   - selected: The text and the icon while the tab is selected, and its ripple.
    ///   - unselected: The text and the icon while it is not. Nil is the same as `selected`.
    public func contentColor(_ selected: Color, unselected: Color? = nil) -> ExpressiveTab {
        var tab = self
        tab.selectedContentColor = selected
        tab.unselectedContentColor = unselected ?? selected
        return tab
    }

    public var body: some View {
        let isSelected = row?.isSelected(value) ?? false
        let selected = selectedContentColor ?? row?.selectedContent ?? theme.primary
        let unselected = unselectedContentColor ?? row?.unselectedContent ?? selected

        Button(changingLabel: { row?.select(value) }) {
            ExpressiveTabFrame {
                label
                    .modifier(TabContentColor(
                        color: isSelected ? selected : unselected,
                        isSelected: isSelected,
                        animation: isSelected ? motion.defaultEffects : motion.fastEffects
                    ))
                ruler
                ruler
            }
            .transformPreference(ExpressiveTabPlacesKey.self) { places in
                // One of each ruler, in the order they are in the frame.
                guard places.count == 2 else { return }
                places = [ExpressiveTabPlace(value: value, content: places[0].content, tab: places[1].tab)]
            }
        }
        // The ripple is always the selected colour: it is seen before the tab counts as selected.
        .buttonStyle(ExpressivePressStyle { label, isPressed in
            label
                .contentShape(Rectangle())
                .expressiveStateLayer(always: selected, in: Rectangle(), isPressed: isPressed, isEnabled: isEnabled)
        })
        .modifier(SpokenTitle(title: spokenTitle))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Measures what it is laid over. The frame lays one over the width the indicator matches, which
    /// only the tab knows, and one over the whole tab.
    private var ruler: some View {
        Color.clear
            .anchorPreference(key: ExpressiveTabPlacesKey.self, value: .bounds) {
                [ExpressiveTabPlace(value: value, content: $0, tab: $0)]
            }
            // The indicator is to know where the tab is going to be and not every step on the way, each
            // of which would start its spring over. A selection made in `withAnimation` has steps.
            .transaction { $0.animation = nil }
    }

    @ViewBuilder private var label: some View {
        switch content {
        case let .label(text, icon, isLeading):
            if isLeading {
                HStack(spacing: ExpressiveTabMetrics.leadingIconToText) {
                    icon
                    text
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, ExpressiveTabMetrics.horizontalPadding)
                .frame(minHeight: ExpressiveTabMetrics.smallHeight)
            } else {
                StackedTabLabel(text: text, icon: icon)
            }
        case let .custom(view):
            view
        }
    }
}

/// Compose's `TabBaselineLayout` with its one length in `sp`.
private struct StackedTabLabel: View {
    /// `IconDistanceFromBaseline`, which grows with the text.
    @ScaledMetric(relativeTo: .subheadline) private var iconToBaseline = ExpressiveTabMetrics.iconToBaseline

    let text: AnyView?
    let icon: AnyView?

    var body: some View {
        ExpressiveTabBaselineLayout(hasText: text != nil, iconToBaseline: iconToBaseline) {
            text.multilineTextAlignment(.center)
            icon
        }
    }
}

/// The symbol of a tab, which is another one while the tab is selected.
private struct TabSymbol: View {
    @Environment(\.expressiveTabRow) private var row

    let name: String
    let selectedName: String?
    let value: AnyHashable

    var body: some View {
        let isSelected = row?.isSelected(value) ?? false
        Image(systemName: isSelected ? selectedName ?? name : name)
            .expressiveIconSize(ExpressiveTabMetrics.iconSize)
            .accessibilityHidden(true)
    }
}

/// `TabTransition`: fades the colour of whatever is in the tab, and nothing else about it.
///
/// An animation on the content would also carry along what the content changes by being selected: a
/// filled symbol would fade in over the outlined one, and a new line of text would slide to its
/// place. In Compose they are simply there. From iOS 17 the animation can be kept to the colour.
/// Before it, the rest comes along. The items of a navigation bar have it too.
struct TabContentColor: ViewModifier {
    let color: Color
    let isSelected: Bool
    let animation: Animation?

    func body(content: Content) -> some View {
        if #available(iOS 17, macOS 14, *) {
            // The first line keeps out the animation of a selection made in `withAnimation`.
            content
                .animation(nil, value: isSelected)
                .modifier(FadingColor(color: color, animation: animation))
        } else {
            content
                .expressiveContentColor(color)
                .animation(animation, value: color)
        }
    }

    @available(iOS 17, macOS 14, *)
    private struct FadingColor: ViewModifier {
        @Environment(\.self) private var environment

        let color: Color
        let animation: Animation?

        func body(content: Content) -> some View {
            content.animation(animation) { $0.modifier(Paint(color: color.resolve(in: environment))) }
        }
    }

    /// The colour on this frame. Text takes the colour it is given with the animation it is given,
    /// so it has to be handed each step.
    @available(iOS 17, macOS 14, *)
    private struct Paint: ViewModifier, Animatable {
        var color: Color.Resolved

        var animatableData: Color.Resolved.AnimatableData {
            get { color.animatableData }
            set { color.animatableData = newValue }
        }

        func body(content: Content) -> some View { content.expressiveContentColor(Color(color)) }
    }
}

private struct SpokenTitle: ViewModifier {
    let title: Text?

    func body(content: Content) -> some View {
        if let title {
            content.accessibilityLabel(title)
        } else {
            content
        }
    }
}
