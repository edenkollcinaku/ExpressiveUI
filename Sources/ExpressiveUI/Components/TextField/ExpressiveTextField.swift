import SwiftUI

/// How much a text field stands out from the page.
public enum ExpressiveTextFieldVariant: Sendable, Hashable {
    /// `TextField`. A filled container with a line along its bottom edge: the more visible of the
    /// two, for a field on its own or among other content.
    case filled
    /// `OutlinedTextField`. A border and nothing in it, for a form, where several fields together
    /// would be heavy.
    case outlined
}

/// Where a text field's label goes. Compose's `TextFieldLabelPosition`.
///
/// `isAlwaysMinimized` keeps the label small, so that the placeholder, prefix and suffix are seen in
/// an empty field too. Without it the label lies where the text will be until the field is focused
/// or has text.
public enum ExpressiveTextFieldLabelPosition: Equatable {
    /// Over the text, inside the container. A filled field's own.
    case inside(
        isAlwaysMinimized: Bool = false,
        minimizedAlignment: HorizontalAlignment = .leading,
        expandedAlignment: HorizontalAlignment = .leading
    )
    /// Inside while it is expanded, in a gap in the border once it is not. An outlined field's own.
    case cutout(
        isAlwaysMinimized: Bool = false,
        minimizedAlignment: HorizontalAlignment = .leading,
        expandedAlignment: HorizontalAlignment = .leading
    )
    /// On top of the container, and always small.
    case above(alignment: HorizontalAlignment = .leading)

    /// `showExpandedLabel`.
    var expands: Bool {
        switch self {
        case let .inside(isAlwaysMinimized, _, _), let .cutout(isAlwaysMinimized, _, _): return !isAlwaysMinimized
        case .above: return false
        }
    }

    var minimizedAlignment: HorizontalAlignment {
        switch self {
        case let .inside(_, alignment, _), let .cutout(_, alignment, _), let .above(alignment): return alignment
        }
    }

    var expandedAlignment: HorizontalAlignment {
        switch self {
        case let .inside(_, _, alignment), let .cutout(_, _, alignment), let .above(alignment): return alignment
        }
    }

    var placement: ExpressiveTextFieldGeometry.Label {
        switch self {
        case .inside: return .inside
        case .cutout: return .cutout
        case .above: return .above
        }
    }
}

/// How many lines a text field shows. Compose's `TextFieldLineLimits`.
public enum ExpressiveTextFieldLineLimits: Equatable, Sendable {
    /// One line, which scrolls sideways.
    case singleLine
    /// Grows with the text, from the first number of lines to the second, and scrolls past that.
    case multiLine(ClosedRange<Int> = 1...Int.max)

    var range: ClosedRange<Int> {
        switch self {
        case .singleLine:
            return 1...1
        case let .multiLine(range):
            let lower = max(range.lowerBound, 1)
            return lower...max(range.upperBound, lower)
        }
    }
}

/// Material 3's text field, filled or outlined.
///
/// ```swift
/// ExpressiveTextField("Email", text: $email)
///
/// ExpressiveTextField(
///     "Email", text: $email, variant: .outlined, supportingText: "We never share it",
///     leadingIcon: { Image(systemName: "envelope") }
/// )
/// ```
///
/// The text itself is a SwiftUI `TextField`, so everything that shapes one works from the outside:
/// `keyboardType`, `textContentType`, `submitLabel`, `onSubmit`, `focused`, `disabled`. A tap
/// anywhere on the container focuses it, as on Android.
///
/// The field is as wide as it is offered. Left to itself — `fixedSize()` — it is 280, and grows with
/// its text.
///
/// For a password use ``ExpressiveSecureField``.
public struct ExpressiveTextField<
    Label: View, Placeholder: View, LeadingIcon: View, TrailingIcon: View,
    Prefix: View, Suffix: View, SupportingText: View
>: View {
    @Environment(\.expressiveDropdownAnchor) private var dropdown
    @Environment(\.expressiveDropdownIsOpen) private var isDropdownOpen
    @FocusState private var isFocused: Bool

    private let text: Binding<String>
    private let appearance: ExpressiveTextFieldAppearance
    private let lineLimits: ExpressiveTextFieldLineLimits
    private let isError: Bool
    private let errorMessage: LocalizedStringResource
    private let isReadOnly: Bool
    private let outputTransformation: ExpressiveOutputTransformation?
    private var selection: ExpressiveTextFieldSelection?
    private let label: Label
    private let placeholder: Placeholder
    private let leadingIcon: LeadingIcon
    private let trailingIcon: TrailingIcon
    private let prefix: Prefix
    private let suffix: Suffix
    private let supportingText: SupportingText

    /// A text field whose every slot is a view of yours.
    ///
    /// - Parameters:
    ///   - lineLimits: `lineLimits`. One line unless you say otherwise.
    ///   - labelPosition: `labelPosition`. Nil is the variant's own.
    ///   - isError: draws the field in the error colours and tells assistive technology.
    ///   - errorMessage: what is wrong, for VoiceOver. It is not drawn: put it in `supportingText`
    ///     too if it should be.
    ///   - isReadOnly: the text can be focused, selected and copied, but not changed.
    ///   - outputTransformation: `outputTransformation`: shows the text formatted, a card number in fours
    ///     say, while the binding keeps it as it is.
    ///   - contentPadding: `contentPadding`, the room between the container and what is in it.
    ///   - minHeight: `TextFieldDefaults.MinHeight`. Less makes a dense field, together with a
    ///     smaller `contentPadding`; more makes a tall one.
    ///   - shape: Nil is Material's. `ExpressiveCornerShape(12)` is Compose's `roundedShape`.
    ///   - textStyle: the role the text is set in.
    public init(
        text: Binding<String>,
        variant: ExpressiveTextFieldVariant = .filled,
        lineLimits: ExpressiveTextFieldLineLimits = .singleLine,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
        isReadOnly: Bool = false,
        outputTransformation: ExpressiveOutputTransformation? = nil,
        contentPadding: EdgeInsets? = nil,
        minHeight: CGFloat = 56,
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTextFieldColors = ExpressiveTextFieldColors(),
        textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> = \.bodyLarge,
        @ViewBuilder label: () -> Label,
        @ViewBuilder placeholder: () -> Placeholder = { EmptyView() },
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() },
        @ViewBuilder trailingIcon: () -> TrailingIcon = { EmptyView() },
        @ViewBuilder prefix: () -> Prefix = { EmptyView() },
        @ViewBuilder suffix: () -> Suffix = { EmptyView() },
        @ViewBuilder supportingText: () -> SupportingText = { EmptyView() }
    ) {
        self.text = text
        self.lineLimits = lineLimits
        self.isError = isError
        self.errorMessage = errorMessage
        self.isReadOnly = isReadOnly
        self.outputTransformation = outputTransformation
        self.label = label()
        self.placeholder = placeholder()
        self.leadingIcon = leadingIcon()
        self.trailingIcon = trailingIcon()
        self.prefix = prefix()
        self.suffix = suffix()
        self.supportingText = supportingText()
        appearance = ExpressiveTextFieldAppearance(
            variant: variant,
            labelPosition: labelPosition,
            contentPadding: contentPadding,
            minHeight: minHeight,
            shape: shape,
            colors: colors,
            textStyle: textStyle
        )
    }

    public var body: some View {
        ExpressiveTextFieldDecoration(
            appearance: appearance,
            isEmpty: shownText.isEmpty,
            // A field keeps its place while its menu is open.
            isFocused: isFocused || isDropdownOpen,
            isError: isError,
            errorMessage: errorMessage,
            lineLimits: lineLimits
        ) {
            input.focused($isFocused)
        } label: {
            label
        } placeholder: {
            placeholder
        } leadingIcon: {
            leadingIcon
        } trailingIcon: {
            trailingIcon
        } prefix: {
            prefix
        } suffix: {
            suffix
        } supportingText: {
            supportingText
        }
        .contentShape(Rectangle())
        .onTapGesture { focus() }
    }

    /// Follows the caret and the selection, and moves them: `TextFieldState.selection`. It counts in the
    /// text of the binding, whatever an ``ExpressiveOutputTransformation`` shows for it.
    ///
    /// ```swift
    /// ExpressiveTextField("Name", text: $name)
    ///     .selection($selection)
    ///     .focused($isFocused)
    ///     .onChange(of: isFocused) {
    ///         if isFocused { selection = TextSelection(range: name.startIndex..<name.endIndex) }
    ///     }
    /// ```
    ///
    /// Set it in a field that has the focus. The platform puts the caret somewhere itself when it gives a field
    /// the focus, and whatever was selected before that is lost.
    @available(iOS 18.0, macOS 15.0, *)
    public func selection(_ selection: Binding<TextSelection?>) -> Self {
        var field = self
        field.selection = ExpressiveTextFieldSelection(selection)
        return field
    }

    /// What is on the screen, which is also what the label makes way for.
    private var shownText: String {
        guard let outputTransformation else { return text.wrappedValue }
        return ExpressiveShownText(text.wrappedValue, outputTransformation).shown
    }

    @ViewBuilder
    private var input: some View {
        let axis: Axis = lineLimits == .singleLine ? .horizontal : .vertical
        if readsOnly {
            ExpressiveReadOnlyText(text: shownText, isSingleLine: lineLimits == .singleLine)
        } else if let outputTransformation {
            ExpressiveTransformedInput(
                text: text, transformation: outputTransformation, axis: axis, selection: selection
            )
        } else {
            ExpressivePlatformInput(text: text, axis: axis, selection: selection)
        }
    }

    /// The menu of a field that cannot be typed in is all there is to change it with.
    private var readsOnly: Bool { isReadOnly || dropdown?.isEditable == false }

    private func focus() {
        isFocused = true
        guard readsOnly else { return }
        // Text that is not a field loses the focus again to the keyboard going away, if there was
        // one up, so it is asked for once more when that is over.
        DispatchQueue.main.async { isFocused = true }
    }
}

public extension ExpressiveTextField
where Label == Text?, Placeholder == Text?, Prefix == Text?, Suffix == Text?, SupportingText == Text? {
    /// A text field whose words are plain text. The other initialiser takes views, and so a string
    /// that is only known at run time: `Text(verbatim: name)`.
    ///
    /// See the other initialiser for the parameters.
    init(
        _ label: LocalizedStringKey? = nil,
        text: Binding<String>,
        variant: ExpressiveTextFieldVariant = .filled,
        lineLimits: ExpressiveTextFieldLineLimits = .singleLine,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        placeholder: LocalizedStringKey? = nil,
        prefix: LocalizedStringKey? = nil,
        suffix: LocalizedStringKey? = nil,
        supportingText: LocalizedStringKey? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
        isReadOnly: Bool = false,
        outputTransformation: ExpressiveOutputTransformation? = nil,
        contentPadding: EdgeInsets? = nil,
        minHeight: CGFloat = 56,
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTextFieldColors = ExpressiveTextFieldColors(),
        textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> = \.bodyLarge,
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() },
        @ViewBuilder trailingIcon: () -> TrailingIcon = { EmptyView() }
    ) {
        self.init(
            text: text,
            variant: variant,
            lineLimits: lineLimits,
            labelPosition: labelPosition,
            isError: isError,
            errorMessage: errorMessage,
            isReadOnly: isReadOnly,
            outputTransformation: outputTransformation,
            contentPadding: contentPadding,
            minHeight: minHeight,
            shape: shape,
            colors: colors,
            textStyle: textStyle,
            label: { label.map { Text($0) } },
            placeholder: { placeholder.map { Text($0) } },
            leadingIcon: leadingIcon,
            trailingIcon: trailingIcon,
            prefix: { prefix.map { Text($0) } },
            suffix: { suffix.map { Text($0) } },
            supportingText: { supportingText.map { Text($0) } }
        )
    }
}

/// The text of a read-only field: it takes the focus, so the field looks focused, and can be selected
/// and copied. A platform text field cannot be read-only without being disabled as well, and one
/// that refuses every change would still bring up a keyboard.
struct ExpressiveReadOnlyText: View {
    @Environment(\.expressiveDropdownAnchor) private var dropdown

    let text: String
    let isSingleLine: Bool

    var body: some View {
        // Text that is longer than the field is there to be read, so it scrolls as it does on Android.
        ScrollView(isSingleLine ? .horizontal : .vertical, showsIndicators: !isSingleLine) {
            Text(verbatim: isSingleLine ? text.replacingOccurrences(of: "\n", with: " ") : text)
                .lineLimit(isSingleLine ? 1 : nil)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        // What scrolls has no baseline of its own, and would be taken for something other than text.
        .alignmentGuide(.firstTextBaseline) { _ in 0 }
        .modifier(Selectable(isSelectable: dropdown == nil))
        #if os(macOS)
        // A scroll view there keeps its clicks to itself, and this one is wanted by the menu.
        .allowsHitTesting(dropdown == nil)
        #endif
        .modifier(Focusable())
        // One element, as a field is, which the decoration names. Left alone it is a scroll view with
        // nothing in it to read.
        .accessibilityElement(children: .ignore)
        .modifier(Semantics(text: text, dropdown: dropdown))
    }

    /// The choice in a dropdown is a button. Selecting text would be in the way of pressing it.
    private struct Selectable: ViewModifier {
        let isSelectable: Bool

        func body(content: Content) -> some View {
            if isSelectable { content.textSelection(.enabled) } else { content }
        }
    }

    /// `Role.DropdownList` for a field with a menu, which iOS has no trait for: a button that says what
    /// is chosen and whether it is open.
    private struct Semantics: ViewModifier {
        let text: String
        let dropdown: ExpressiveDropdownAnchor?

        func body(content: Content) -> some View {
            if let dropdown {
                content
                    .accessibilityValue(text.isEmpty ? dropdown.state : Text("\(text), \(dropdown.state)"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { dropdown.toggle(.field) }
            } else {
                content
                    .accessibilityValue(Text(verbatim: text))
                    .accessibilityAddTraits(.isStaticText)
            }
        }
    }

    /// iOS 16 has nothing to focus but fields and buttons. There the text can still be copied.
    private struct Focusable: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 17.0, macOS 14.0, *) {
                content.focusable(interactions: .edit).focusEffectDisabled()
            } else {
                content
            }
        }
    }
}
