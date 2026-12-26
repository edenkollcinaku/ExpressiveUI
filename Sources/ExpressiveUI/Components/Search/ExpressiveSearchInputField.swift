import SwiftUI

/// The words a search bar has of its own, for an app that is not in English. The tooltips of its
/// buttons say them, and VoiceOver does.
///
/// The placeholder names the field, so `search` is only heard on a bar without one.
public struct ExpressiveSearchBarLabels {
    public var search: LocalizedStringKey
    public var back: LocalizedStringKey
    public var clear: LocalizedStringKey
    /// Said of the field while the results are up. `m3c_suggestions_available`.
    public var suggestionsAvailable: LocalizedStringKey

    public init(
        search: LocalizedStringKey = "Search",
        back: LocalizedStringKey = "Back",
        clear: LocalizedStringKey = "Clear",
        suggestionsAvailable: LocalizedStringKey = "Suggestions below"
    ) {
        self.search = search
        self.back = back
        self.clear = clear
        self.suggestionsAvailable = suggestionsAvailable
    }
}

/// What a bar and the view it opens draw their input field from.
struct ExpressiveSearchFieldOptions {
    var placeholder: Text?
    var prefix: Text?
    var suffix: Text?
    var isReadOnly = false
    var lineLimits = ExpressiveTextFieldLineLimits.singleLine
    var textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> = \.bodyLarge
    var shape = ExpressiveCornerShape(.full)
    var showsClearButton = true
    var colors = ExpressiveSearchBarColors()
    var isContained = false
    var labels = ExpressiveSearchBarLabels()
    /// Nil for the magnifying glass that becomes a back button. Given whether the results are up.
    var leadingIcon: ((Bool) -> AnyView)?
}

/// `SearchBarDefaults.InputField`: the row of icon, query and trailing content that a bar and the
/// view it opens both have, each its own.
struct ExpressiveSearchInputField<Trailing: View>: View {
    enum Role {
        /// A field that filters what is already on the page.
        case inPlace
        /// The bar while it is closed. It does not take the keyboard: whatever is done to it opens it.
        case bar(isOpen: Bool, open: () -> Void)
        /// The field at the top of the results.
        case view(isLeaving: Bool, close: () -> Void)
    }

    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveFocusIndication) private var focusIndication
    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var isFocused: Bool

    let text: Binding<String>
    let options: ExpressiveSearchFieldOptions
    let role: Role
    let onSubmit: (String) -> Void
    let trailing: Trailing

    var body: some View {
        ExpressiveTextFieldDecoration(
            appearance: ExpressiveTextFieldAppearance(
                shape: options.shape,
                colors: colors,
                textStyle: options.textStyle
            ),
            isEmpty: text.wrappedValue.isEmpty,
            isFocused: isFocused && !isBar,
            lineLimits: options.lineLimits,
            spokenName: Text(options.labels.search),
            spokenHint: isView ? Text(options.labels.suggestionsAvailable) : nil
        ) {
            input.focused($isFocused)
        } placeholder: {
            options.placeholder
        } leadingIcon: {
            leadingIcon
                // The way out of the view, which a disabled bar still has.
                .environment(\.isEnabled, isEnabled || isView)
                .buttonStyle(.expressiveSearchIcon(disabled: disabledPalette?.leadingIcon))
                .offset(x: ExpressiveSearchMetrics.iconOffset)
        } trailingIcon: {
            if showsClearButton || !expressiveIsEmpty(trailing) {
                HStack(spacing: 0) {
                    if showsClearButton { clearButton }
                    if !expressiveIsEmpty(trailing) { trailing.expressiveInteractiveSize() }
                }
                .buttonStyle(.expressiveSearchIcon(disabled: disabledPalette?.trailingIcon))
                .offset(x: -ExpressiveSearchMetrics.iconOffset)
            }
        } prefix: {
            options.prefix
        } suffix: {
            options.suffix
        }
        .background { focusHighlight }
        .contentShape(Rectangle())
        .onTapGesture(perform: tap)
        .onAppear(perform: takeFocus)
        .onChange(of: isLeaving) { isLeaving in
            // The keyboard starts to go when the view does, not when the view is gone.
            if isLeaving { isFocused = false } else { takeFocus() }
        }
    }

    private var colors: ExpressiveTextFieldColors {
        options.colors.resolvedInputField(isContained: options.isContained, in: scheme)
    }

    /// The slots of a disabled field are faded already, and its buttons would fade them once more.
    private var disabledPalette: ExpressiveTextFieldPalette? {
        isEnabled ? nil : colors.resolved(for: .disabled, variant: .filled, in: scheme)
    }

    // MARK: The query

    @ViewBuilder
    private var input: some View {
        switch role {
        case let .bar(_, open):
            Button(action: open) {
                Text(verbatim: text.wrappedValue)
                    .lineLimit(options.lineLimits.range)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Where nothing is drawn, iOS gives the touch to the next button that is near.
                    .contentShape(Rectangle())
            }
            .buttonStyle(ExpressivePressStyle { label, _ in label })
            .modifier(OpensFromKeyboard(text: options.isReadOnly ? nil : text, open: open))
            .accessibilityValue(Text(verbatim: text.wrappedValue))
            .accessibilityRemoveTraits(.isButton)
            .accessibilityAddTraits(.isSearchField)
        case .inPlace, .view:
            Group {
                if options.isReadOnly {
                    ExpressiveReadOnlyText(text: text.wrappedValue, isSingleLine: options.lineLimits == .singleLine)
                } else {
                    TextField(text: text, axis: options.lineLimits == .singleLine ? .horizontal : .vertical) {
                        EmptyView()
                    }
                    .textFieldStyle(.plain)
                    .lineLimit(1...)
                }
            }
            .submitLabel(.search)
            .onSubmit { onSubmit(text.wrappedValue) }
            .accessibilityAddTraits(.isSearchField)
        }
    }

    private func tap() {
        guard isEnabled else { return }
        if case let .bar(_, open) = role { open() } else { isFocused = true }
    }

    /// Once the field is in a window: asked for before that, the focus goes nowhere.
    private func takeFocus() {
        guard isView else { return }
        DispatchQueue.main.async { isFocused = true }
    }

    private var isBar: Bool {
        if case .bar = role { return true }
        return false
    }

    private var isView: Bool {
        if case .view = role { return true }
        return false
    }

    private var isLeaving: Bool {
        if case let .view(isLeaving, _) = role { return isLeaving }
        return false
    }

    /// `SearchBarState.isExpanded`, which the closed bar shows as well: it can be seen through a view
    /// that is still fading in.
    private var isOpen: Bool {
        switch role {
        case .inPlace: return false
        case let .bar(isOpen, _): return isOpen
        case .view: return true
        }
    }

    // MARK: The slots

    @ViewBuilder
    private var leadingIcon: some View {
        if let icon = options.leadingIcon {
            icon(isOpen)
        } else if case let .view(_, close) = role {
            Button(action: close) {
                Label { Text(options.labels.back) } icon: { Image(systemName: "arrow.backward") }
            }
            .expressiveTooltip(options.labels.back)
        } else {
            Image(systemName: isOpen ? "arrow.backward" : "magnifyingglass").accessibilityHidden(true)
        }
    }

    private var showsClearButton: Bool {
        options.showsClearButton && !options.isReadOnly && !text.wrappedValue.isEmpty
    }

    private var clearButton: some View {
        Button(changingLabel: {
            text.wrappedValue = ""
            // Clearing is not leaving. The next query can be typed at once.
            if !isBar { isFocused = true }
        }) {
            Label { Text(options.labels.clear) } icon: { Image(systemName: "xmark") }
        }
        .expressiveTooltip(options.labels.clear)
    }

    /// A field shows the focus with its caret. The closed bar has none, so the keyboard would
    /// otherwise land on it unseen.
    @ViewBuilder
    private var focusHighlight: some View {
        if isBar {
            let isVisible = isFocused && isEnabled
            if focusIndication == .insetRing {
                ExpressiveFocusRing(shape: options.shape, isVisible: isVisible)
            } else {
                options.shape.fill(scheme.onSurface.opacity(isVisible ? ExpressiveStateOpacity.focused : 0))
            }
        }
    }
}

extension ButtonStyle where Self == ExpressiveIconButtonStyle {
    /// What a button in a slot of a search bar or its app bar is until it says otherwise: Compose's
    /// `IconButton(onClick)`, which stays round while it is pressed.
    ///
    /// - Parameter disabled: Its icon while it is disabled. Nil fades what it has otherwise.
    static func expressiveSearchIcon(disabled: Color? = nil) -> ExpressiveIconButtonStyle {
        let round = ExpressiveCornerShape(.full)
        return .expressiveIcon(
            .standard, shape: .custom(round, pressed: round), colors: ExpressiveButtonColors(disabledContent: disabled)
        )
    }
}

/// `onPreviewKeyEvent` and the typing `InputField` listens for: with the keyboard on it, a closed bar
/// is opened by the down key and by anything that would have been typed into it.
private struct OpensFromKeyboard: ViewModifier {
    let text: Binding<String>?
    let open: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            content
                .onKeyPress(.downArrow) {
                    open()
                    return .handled
                }
                .onKeyPress(characters: .alphanumerics.union(.punctuationCharacters).union(.symbols)) { press in
                    guard let text, press.modifiers.isDisjoint(with: [.command, .control, .option]) else {
                        return .ignored
                    }
                    text.wrappedValue += press.characters
                    open()
                    return .handled
                }
        } else {
            content
        }
    }
}
