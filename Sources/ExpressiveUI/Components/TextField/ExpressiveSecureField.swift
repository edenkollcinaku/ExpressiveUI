import SwiftUI

/// Material 3's text field for a password, filled or outlined. Compose's `SecureTextField` and
/// `OutlinedSecureTextField`.
///
/// ```swift
/// ExpressiveSecureField("Password", text: $password, isRevealed: $isRevealed)
///     .textContentType(.password)
/// ```
///
/// Given a binding it draws the eye that Google's own sample puts in the trailing slot. Without one
/// the text stays hidden and the slot is yours.
///
/// The text is typed into the platform's `SecureField`, so it is kept out of the pasteboard, the
/// keyboard's memory and screenshots as any password is. The bullets are the platform's too, and it
/// shows the last letter typed for a moment, which Compose calls `RevealLastTyped`.
public struct ExpressiveSecureField<
    Label: View, Placeholder: View, LeadingIcon: View, TrailingIcon: View,
    Prefix: View, Suffix: View, SupportingText: View
>: View {
    /// Which of the two fields is being typed into. See `input`.
    private enum Input: Hashable { case hidden, revealed }

    @FocusState private var focus: Input?
    @State private var isHidingAgain = false

    private let text: Binding<String>
    private let isRevealed: Bool
    private let appearance: ExpressiveTextFieldAppearance
    private let isError: Bool
    private let errorMessage: LocalizedStringResource
    private let label: Label
    private let placeholder: Placeholder
    private let leadingIcon: LeadingIcon
    private let trailingIcon: TrailingIcon
    private let prefix: Prefix
    private let suffix: Suffix
    private let supportingText: SupportingText

    /// A secure field whose every slot is a view of yours. ``ExpressiveRevealButton`` is the eye, for
    /// the trailing one.
    ///
    /// - Parameter isRevealed: `textObfuscationMode`: whether the text can be read.
    ///
    /// See ``ExpressiveTextField`` for the rest.
    public init(
        text: Binding<String>,
        isRevealed: Bool = false,
        variant: ExpressiveTextFieldVariant = .filled,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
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
        self.isRevealed = isRevealed
        self.isError = isError
        self.errorMessage = errorMessage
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
            isEmpty: text.wrappedValue.isEmpty,
            isFocused: focus != nil,
            isError: isError,
            errorMessage: errorMessage
        ) {
            input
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
        .onTapGesture { focus = Self.input(isRevealed: isRevealed) }
        .onChange(of: isRevealed) { isRevealed in
            guard focus != nil else { return }
            isHidingAgain = !isRevealed
            focus = Self.input(isRevealed: isRevealed)
        }
        .onChange(of: focus) { if $0 == nil { isHidingAgain = false } }
        .modifier(KeptText(isHidingAgain: $isHidingAgain))
    }

    private static func input(isRevealed: Bool) -> Input { isRevealed ? .revealed : .hidden }

    /// Both fields, one over the other, with only one to be seen or touched. Swapping one for the
    /// other would take the keyboard down with it; handing the focus across leaves it up.
    private var input: some View {
        ZStack(alignment: Alignment(horizontal: .leading, vertical: .firstTextBaseline)) {
            TextField(text: text) { EmptyView() }
                .autocorrectionDisabled()
                .modifier(PlainCapitalization())
                .focused($focus, equals: .revealed)
                .modifier(Shown(isShown: isRevealed, isFocused: focus == .revealed))
            SecureField(text: text) { EmptyView() }
                .focused($focus, equals: .hidden)
                .modifier(Shown(isShown: !isRevealed, isFocused: focus == .hidden))
        }
        .textFieldStyle(.plain)
    }

    private struct Shown: ViewModifier {
        let isShown: Bool
        let isFocused: Bool

        func body(content: Content) -> some View {
            content
                .opacity(isShown ? 1 : 0)
                // Whatever is animating as the eye is pressed, the text is readable or it is not.
                .animation(nil, value: isShown)
                .allowsHitTesting(isShown)
                .accessibilityHidden(!isShown)
                // The tab key and a caller's own `focused` would find the field that cannot be seen.
                // It lets go of the focus before it is put out of their reach.
                .disabled(!isShown && !isFocused)
        }
    }

    /// UIKit empties a secure field at the first key after it has been given the focus. That would
    /// throw away a password that was only being looked at, so as the field takes over its text is put
    /// in anew: that counts as the key, and what is typed next is added.
    private struct KeptText: ViewModifier {
        @Binding var isHidingAgain: Bool

        func body(content: Content) -> some View {
            #if canImport(UIKit)
            content.onReceive(
                NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)
            ) { notification in
                guard isHidingAgain, let field = notification.object as? UITextField, field.isSecureTextEntry
                else { return }
                isHidingAgain = false
                guard let text = field.text, !text.isEmpty else { return }
                field.text = ""
                field.insertText(text)
            }
            #else
            content
            #endif
        }
    }

    /// A password that is being shown is still not a sentence.
    private struct PlainCapitalization: ViewModifier {
        func body(content: Content) -> some View {
            #if os(iOS)
            content.textInputAutocapitalization(.never)
            #else
            content
            #endif
        }
    }
}

public extension ExpressiveSecureField
where Label == Text?, Placeholder == Text?, Prefix == Text?, Suffix == Text?, SupportingText == Text? {
    /// A secure field whose words are plain text, and whose trailing slot is yours.
    init(
        _ label: LocalizedStringKey? = nil,
        text: Binding<String>,
        isRevealed: Bool = false,
        variant: ExpressiveTextFieldVariant = .filled,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        placeholder: LocalizedStringKey? = nil,
        prefix: LocalizedStringKey? = nil,
        suffix: LocalizedStringKey? = nil,
        supportingText: LocalizedStringKey? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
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
            isRevealed: isRevealed,
            variant: variant,
            labelPosition: labelPosition,
            isError: isError,
            errorMessage: errorMessage,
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

public extension ExpressiveSecureField
where Label == Text?, Placeholder == Text?, Prefix == Text?, Suffix == Text?, SupportingText == Text?,
    TrailingIcon == ExpressiveRevealButton {
    /// A secure field with an eye at its end that shows and hides the text.
    init(
        _ label: LocalizedStringKey? = nil,
        text: Binding<String>,
        isRevealed: Binding<Bool>,
        variant: ExpressiveTextFieldVariant = .filled,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        placeholder: LocalizedStringKey? = nil,
        prefix: LocalizedStringKey? = nil,
        suffix: LocalizedStringKey? = nil,
        supportingText: LocalizedStringKey? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
        contentPadding: EdgeInsets? = nil,
        minHeight: CGFloat = 56,
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTextFieldColors = ExpressiveTextFieldColors(),
        textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> = \.bodyLarge,
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() }
    ) {
        self.init(
            label,
            text: text,
            isRevealed: isRevealed.wrappedValue,
            variant: variant,
            labelPosition: labelPosition,
            placeholder: placeholder,
            prefix: prefix,
            suffix: suffix,
            supportingText: supportingText,
            isError: isError,
            errorMessage: errorMessage,
            contentPadding: contentPadding,
            minHeight: minHeight,
            shape: shape,
            colors: colors,
            textStyle: textStyle,
            leadingIcon: leadingIcon,
            trailingIcon: { ExpressiveRevealButton(isRevealed: isRevealed) }
        )
    }
}

/// The eye in a password field: an open one while the text is hidden, a struck out one while it can
/// be read. It is what a tap will do, not what is so, as in Google's sample.
///
/// ``ExpressiveSecureField`` draws it when it is given a binding. Use it yourself in a trailing slot
/// that holds more than the eye.
public struct ExpressiveRevealButton: View {
    @Environment(\.expressiveContentColor) private var contentColor

    @Binding private var isRevealed: Bool
    private let showLabel: LocalizedStringKey
    private let hideLabel: LocalizedStringKey

    public init(
        isRevealed: Binding<Bool>,
        showLabel: LocalizedStringKey = "Show password",
        hideLabel: LocalizedStringKey = "Hide password"
    ) {
        _isRevealed = isRevealed
        self.showLabel = showLabel
        self.hideLabel = hideLabel
    }

    public var body: some View {
        Button(changingLabel: { isRevealed.toggle() }) {
            Image(systemName: isRevealed ? "eye.slash.fill" : "eye.fill")
                // The symbol is wider for its size than Material's eye. At 20 it is as wide as the one
                // drawn in a box of 24.
                .expressiveIconSize(20)
        }
        // The field hands its slots a colour that has already been faded if it is disabled.
        .buttonStyle(.expressiveIcon(.standard, colors: ExpressiveButtonColors(disabledContent: contentColor)))
        .accessibilityLabel(Text(isRevealed ? hideLabel : showLabel))
    }
}
