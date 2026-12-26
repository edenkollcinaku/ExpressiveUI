// Ported from `CommonDecorationBox` in Compose Material3's `internal/TextFieldImpl.kt`, and from
// `TextFieldDefaults.Container`. Copyright 2022 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// How a text field is drawn, apart from what is in it.
struct ExpressiveTextFieldAppearance {
    var variant = ExpressiveTextFieldVariant.filled
    /// Nil is the variant's own: inside a filled field, in the border of an outlined one.
    var labelPosition: ExpressiveTextFieldLabelPosition?
    /// Nil is Material's for the label position in use.
    var contentPadding: EdgeInsets?
    var minHeight = ExpressiveTextFieldMetrics.minHeight
    /// Nil is the variant's own, from the corner scale.
    var shape: ExpressiveCornerShape?
    var colors = ExpressiveTextFieldColors()
    var textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> = \.bodyLarge
    var indicatorThickness = ExpressiveTextFieldMetrics.unfocusedIndicatorThickness
    var focusedIndicatorThickness = ExpressiveTextFieldMetrics.focusedIndicatorThickness

    var resolvedLabelPosition: ExpressiveTextFieldLabelPosition {
        labelPosition ?? (variant == .filled ? .inside() : .cutout())
    }
}

/// Everything around the text of a text field, for an input of your own: the container, the label that gets
/// out of the way, the icons, the affixes and the supporting text. Compose's `TextFieldDefaults.decorator`.
///
/// It knows nothing of typing. Whatever you put in it is set on Material's line, in Material's type and
/// colours, and `isEmpty` says whether the label may lie over it:
///
/// ```swift
/// ExpressiveTextFieldDecoration(isEmpty: amount == nil) {
///     TextField(value: $amount, format: .number) { EmptyView() }
/// } label: {
///     Text("Amount")
/// }
/// ```
///
/// For VoiceOver a `TextField` is named by the label and needs no title of its own, which would be drawn behind
/// the label. An input that is not a field, or more than one, is read as it is with the label before it.
///
/// For text ``ExpressiveTextField`` is this with a field already in it.
public struct ExpressiveTextFieldDecoration<
    Input: View, Label: View, Placeholder: View, LeadingIcon: View, TrailingIcon: View,
    Prefix: View, Suffix: View, SupportingText: View
>: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveTypography) private var typography
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMinimumInteractiveSize) private var interactiveSize
    @Environment(\.isEnabled) private var isEnabled

    @ScaledMetric private var textScale: CGFloat
    @ScaledMetric(relativeTo: .footnote) private var smallScale: CGFloat = 1

    private let appearance: ExpressiveTextFieldAppearance
    private let isEmpty: Bool
    /// Nil if the decoration is to find out for itself.
    private let givenFocus: Bool?
    private let isError: Bool
    private let errorMessage: LocalizedStringResource
    private let lineLimits: ExpressiveTextFieldLineLimits
    /// A field is one thing to VoiceOver, and the words around it are its name. A row of chips is not: a
    /// name would take the place of what each of them says.
    private let isField: Bool
    private let spokenName: Text?
    private let spokenHint: Text?
    private let input: Input
    private let label: Label
    private let placeholder: Placeholder
    private let leadingIcon: LeadingIcon
    private let trailingIcon: TrailingIcon
    private let prefix: Prefix
    private let suffix: Suffix
    private let supportingText: SupportingText

    /// What the springs are taking somewhere. Each is its own animation in Compose, and each is
    /// changed under its own here: one animation around the whole field would also fade the parts
    /// that are meant to change at once.
    @State private var labelProgress: CGFloat
    @State private var placeholderOpacity: Double
    @State private var affixOpacity: Double
    @State private var indicatorThickness: CGFloat

    @FocusState private var ownFocus: Bool
    @Namespace private var namespace

    /// - Parameters:
    ///   - isEmpty: whether there is nothing in the input, which is when the label lies over it and the
    ///     placeholder is seen.
    ///   - isFocused: leave it out for an input that takes the keyboard: the decoration sees when that has
    ///     the focus, and gives it the focus on a tap anywhere on the field. Say it yourself for one that
    ///     does not, true while the calendar or the menu it opens is up.
    ///   - indicatorThickness: `unfocusedIndicatorLineThickness` of a filled field, and
    ///     `unfocusedBorderThickness` of an outlined one.
    ///   - focusedIndicatorThickness: the same while it is focused.
    ///   - input: what the field is for.
    ///
    /// The rest is as in ``ExpressiveTextField``.
    public init(
        isEmpty: Bool,
        isFocused: Bool? = nil,
        variant: ExpressiveTextFieldVariant = .filled,
        lineLimits: ExpressiveTextFieldLineLimits = .singleLine,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
        contentPadding: EdgeInsets? = nil,
        minHeight: CGFloat = 56,
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTextFieldColors = ExpressiveTextFieldColors(),
        textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> = \.bodyLarge,
        indicatorThickness: CGFloat = 1,
        focusedIndicatorThickness: CGFloat = 2,
        @ViewBuilder input: () -> Input,
        @ViewBuilder label: () -> Label = { EmptyView() },
        @ViewBuilder placeholder: () -> Placeholder = { EmptyView() },
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() },
        @ViewBuilder trailingIcon: () -> TrailingIcon = { EmptyView() },
        @ViewBuilder prefix: () -> Prefix = { EmptyView() },
        @ViewBuilder suffix: () -> Suffix = { EmptyView() },
        @ViewBuilder supportingText: () -> SupportingText = { EmptyView() }
    ) {
        self.init(
            appearance: ExpressiveTextFieldAppearance(
                variant: variant,
                labelPosition: labelPosition,
                contentPadding: contentPadding,
                minHeight: minHeight,
                shape: shape,
                colors: colors,
                textStyle: textStyle,
                indicatorThickness: indicatorThickness,
                focusedIndicatorThickness: focusedIndicatorThickness
            ),
            isEmpty: isEmpty,
            isFocused: isFocused,
            isError: isError,
            errorMessage: errorMessage,
            lineLimits: lineLimits,
            isField: Input.self is ExpressiveSingleField.Type,
            input: input,
            label: label,
            placeholder: placeholder,
            leadingIcon: leadingIcon,
            trailingIcon: trailingIcon,
            prefix: prefix,
            suffix: suffix,
            supportingText: supportingText
        )
    }

    /// - Parameters:
    ///   - spokenName: What VoiceOver calls a field with neither a label nor a placeholder.
    ///   - spokenHint: Read after the supporting text, and not drawn.
    init(
        appearance: ExpressiveTextFieldAppearance,
        isEmpty: Bool,
        isFocused: Bool?,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
        lineLimits: ExpressiveTextFieldLineLimits = .singleLine,
        isField: Bool = true,
        spokenName: Text? = nil,
        spokenHint: Text? = nil,
        @ViewBuilder input: () -> Input,
        @ViewBuilder label: () -> Label = { EmptyView() },
        @ViewBuilder placeholder: () -> Placeholder = { EmptyView() },
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() },
        @ViewBuilder trailingIcon: () -> TrailingIcon = { EmptyView() },
        @ViewBuilder prefix: () -> Prefix = { EmptyView() },
        @ViewBuilder suffix: () -> Suffix = { EmptyView() },
        @ViewBuilder supportingText: () -> SupportingText = { EmptyView() }
    ) {
        self.appearance = appearance
        self.isEmpty = isEmpty
        givenFocus = isFocused
        self.isError = isError
        self.errorMessage = errorMessage
        self.lineLimits = lineLimits
        self.isField = isField
        self.spokenName = spokenName
        self.spokenHint = spokenHint
        self.input = input()
        self.label = label()
        self.placeholder = placeholder()
        self.leadingIcon = leadingIcon()
        self.trailingIcon = trailingIcon()
        self.prefix = prefix()
        self.suffix = suffix()
        self.supportingText = supportingText()

        // The role's own curve, which the environment cannot be asked for here.
        _textScale = ScaledMetric(
            wrappedValue: 1, relativeTo: ExpressiveTypography()[keyPath: appearance.textStyle].relativeTo
        )
        let targets = ExpressiveTextFieldTargets(
            phase: ExpressiveTextFieldPhase(isFocused: isFocused ?? false, isEmpty: isEmpty),
            expandsLabel: !expressiveIsEmpty(self.label) && appearance.resolvedLabelPosition.expands,
            appearance: appearance
        )
        _labelProgress = State(initialValue: targets.labelProgress)
        _placeholderOpacity = State(initialValue: targets.placeholderOpacity)
        _affixOpacity = State(initialValue: targets.affixOpacity)
        _indicatorThickness = State(initialValue: targets.indicatorThickness)
    }

    private var isFocused: Bool { givenFocus ?? ownFocus }
    private var hasLabel: Bool { !expressiveIsEmpty(label) }
    private var position: ExpressiveTextFieldLabelPosition { appearance.resolvedLabelPosition }
    private var targets: ExpressiveTextFieldTargets {
        ExpressiveTextFieldTargets(
            phase: ExpressiveTextFieldPhase(isFocused: isFocused, isEmpty: isEmpty),
            expandsLabel: hasLabel && position.expands,
            isEnabled: isEnabled,
            appearance: appearance
        )
    }

    private var palette: ExpressiveTextFieldPalette {
        appearance.colors.resolved(
            for: ExpressiveTextFieldState(isEnabled: isEnabled, isError: isError, isFocused: isFocused),
            variant: appearance.variant,
            in: scheme
        )
    }

    private var geometry: ExpressiveTextFieldGeometry {
        var geometry = ExpressiveTextFieldGeometry()
        geometry.label = position.placement
        geometry.labelProgress = labelProgress
        geometry.minimizedAlignment = position.minimizedAlignment
        geometry.expandedAlignment = position.expandedAlignment
        geometry.isSingleLine = lineLimits == .singleLine
        geometry.contentPadding = appearance.contentPadding
            ?? ExpressiveTextFieldMetrics.contentPadding(hasLabelInside: hasLabel && position.placement == .inside)
        geometry.iconPadding = max((interactiveSize - ExpressiveTextFieldMetrics.iconSize) / 2, 0)
        geometry.minHeight = appearance.minHeight
        geometry.minimizedLabelHalfHeight = typography.bodySmall.lineHeight * smallScale / 2
        geometry.showsPlaceholder = isEmpty && targets.placeholderOpacity > 0
        geometry.showsAffixes = targets.affixOpacity > 0
        return geometry
    }

    public var body: some View {
        let style = typography[keyPath: appearance.textStyle]
        let line = ExpressiveTextFieldLine(style, scale: textScale)
        let palette = palette
        let geometry = geometry

        ExpressiveTextFieldLayout(geometry: geometry, line: line, lines: lineLimits.range, isField: isField) {
            // Where the container goes. It is drawn behind, once the label has been measured.
            Color.clear
                .anchorPreference(key: ExpressiveTextFieldAnchors.self, value: .bounds) {
                    ExpressiveTextFieldAnchors.Value(container: $0)
                }
                .expressiveTextFieldSlot(.container)

            // First, as that is how a button around the field is read.
            if hasLabel {
                ExpressiveTextFieldLabelText(content: label, progress: labelProgress)
                    .expressiveContentColor(palette.label)
                    .animation(motion.fastEffects, value: palette.label)
                    .anchorPreference(key: ExpressiveTextFieldAnchors.self, value: .bounds) {
                        ExpressiveTextFieldAnchors.Value(label: $0)
                    }
                    .allowsHitTesting(false)
                    .modifier(
                        ExpressiveTextFieldLabelSemantics(
                            isReadWithTheField: isField && !isNamedByItsLabel,
                            error: isError && !isField ? Text(errorMessage) : nil,
                            words: expressiveText(in: label), namespace: namespace
                        )
                    )
                    .expressiveTextFieldSlot(.label)
            }

            if !expressiveIsEmpty(leadingIcon) {
                icon(leadingIcon, color: palette.leadingIcon).expressiveTextFieldSlot(.leading)
            }
            if !expressiveIsEmpty(trailingIcon) {
                icon(trailingIcon, color: palette.trailingIcon).expressiveTextFieldSlot(.trailing)
            }
            if !expressiveIsEmpty(prefix) {
                affix(prefix, color: palette.prefix).expressiveTextFieldSlot(.prefix)
            }
            if !expressiveIsEmpty(suffix) {
                affix(suffix, color: palette.suffix).expressiveTextFieldSlot(.suffix)
            }

            if isEmpty, !expressiveIsEmpty(placeholder) {
                slot(placeholder, \.bodyLarge)
                    .expressiveContentColor(palette.placeholder)
                    .opacity(placeholderOpacity)
                    .allowsHitTesting(false)
                    .expressiveAccessibilityHidden(isReadWithTheField(placeholder))
                    .transition(.identity)
                    .expressiveTextFieldSlot(.placeholder)
            }

            input
                .textFieldStyle(.plain)
                .lineLimit(lineLimits == .singleLine ? 1...1 : 1...Int.max)
                .modifier(ExpressiveTextFieldFocus(isFocused: givenFocus == nil ? $ownFocus : nil))
                .font(style.font(scale: textScale))
                .lineSpacing(line.spacing)
                .foregroundStyle(palette.text)
                .tint(appearance.colors.resolvedCursor(isError: isError, in: scheme))
                .modifier(semantics)
                .modifier(ExpressiveTextFieldAlignment())
                .clipShape(ExpressiveTextFieldClip(lineHeight: line.height))
                .expressiveTextFieldSlot(.field)

            if !expressiveIsEmpty(supportingText) {
                slot(supportingText, \.bodySmall)
                    .expressiveContentColor(palette.supportingText)
                    .expressiveAccessibilityHidden(isReadWithTheField(supportingText))
                    .expressiveTextFieldSlot(.supporting)
            }
        }
        .backgroundPreferenceValue(ExpressiveTextFieldAnchors.self) { anchors in
            GeometryReader { proxy in
                if let container = anchors.container.map({ proxy[$0] }) {
                    ExpressiveTextFieldContainer(
                        variant: appearance.variant,
                        shape: shape,
                        fill: palette.container,
                        indicator: palette.indicator,
                        indicatorThickness: indicatorThickness,
                        geometry: geometry,
                        labelSize: anchors.label.map { proxy[$0].size } ?? .zero
                    )
                    .frame(height: container.height)
                    .padding(.top, container.minY)
                }
            }
        }
        // The box, its corners and the words around it change at once on Android, whatever the change
        // came with. Only the colours take their time, on springs of their own.
        .animation(nil, value: look)
        .expressiveMovesAsOne()
        .modifier(ExpressiveTextFieldTap(isFocused: givenFocus == nil ? $ownFocus : nil))
        .onChange(of: targets) { [targets] new in settle(from: targets, to: new) }
        .onChange(of: isError ? errorMessage : nil) { message in
            // Someone typing is not reading the field, so what has just gone wrong is said aloud.
            if let message, isFocused {
                ExpressiveAnnouncement.post(String(localized: message), interrupts: false)
            }
        }
    }

    private var look: ExpressiveTextFieldLook {
        ExpressiveTextFieldLook(
            isError: isError, isEnabled: isEnabled, shape: shape,
            label: expressiveText(in: label), supportingText: expressiveText(in: supportingText)
        )
    }

    private var shape: ExpressiveCornerShape {
        if let shape = appearance.shape { return shape }
        // `CornerExtraSmallTop`, `CornerExtraSmall`.
        return appearance.variant == .filled
            ? ExpressiveCornerShape(top: corners.extraSmall)
            : ExpressiveCornerShape(corners.extraSmall)
    }

    /// An icon, in the 48pt slot `minimumInteractiveComponentSize()` gives it, with the type size
    /// that draws a symbol at Material's 24.
    private func icon<Icon: View>(_ icon: Icon, color: Color) -> some View {
        icon
            .font(.system(size: ExpressiveTextFieldMetrics.iconSize * 5 / 6))
            .imageScale(.medium)
            .expressiveContentColor(color)
            .expressiveInteractiveSize()
    }

    /// The lines a field of several is given are the text's, and the environment would hand them to the
    /// slots as well.
    private func slot<Content: View>(
        _ content: Content, _ role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>
    ) -> some View {
        content.expressiveSlotTextStyle(role).lineLimit(1...)
    }

    private func affix<Affix: View>(_ affix: Affix, color: Color) -> some View {
        slot(affix, \.bodyLarge)
            .expressiveContentColor(color)
            .opacity(affixOpacity)
            .allowsHitTesting(false)
            .expressiveAccessibilityHidden(isReadWithTheField(affix))
    }

    // MARK: Accessibility

    /// Android merges the whole field into one node. Here the words are read with the text they
    /// belong to, and the views they are drawn by are not read again. A slot that holds more than
    /// text speaks for itself, and around an input that is no field they all do.
    private func isReadWithTheField<Slot: View>(_ slot: Slot) -> Bool {
        isField && expressiveText(in: slot) != nil
    }

    /// The name says what the field is for and, in error, what is wrong with it. The supporting text
    /// is the hint, and so is a placeholder in a field that has a label.
    private var semantics: ExpressiveTextFieldSemantics<Label> {
        let placeholder = expressiveText(in: placeholder)
        let isPlaceholderSeen = hasLabel && isEmpty && targets.placeholderOpacity > 0
        return ExpressiveTextFieldSemantics(
            label: isNamedByItsLabel ? label : nil,
            name: [
                isNamedByItsLabel ? nil : hasLabel ? expressiveText(in: label) : placeholder ?? spokenName,
                expressiveText(in: prefix), expressiveText(in: suffix), isError ? Text(errorMessage) : nil,
            ],
            hint: [expressiveText(in: supportingText), isPlaceholderSeen ? placeholder : nil, spokenHint],
            isField: isField,
            namespace: namespace
        )
    }

    /// Asked of the type and not of the label there is just now: the answer decides how the field is
    /// built, and a field that is built anew has lost the focus.
    private var isNamedByItsLabel: Bool {
        !(Label.self == Text.self || Label.self == Text?.self || Label.self == EmptyView.self)
    }

    // MARK: Motion

    /// Works from what it is given and nothing else: this runs in the view as it was before the
    /// change, where the field is still unfocused.
    private func settle(from old: ExpressiveTextFieldTargets, to new: ExpressiveTextFieldTargets) {
        withAnimation(motion.fastSpatial) { labelProgress = new.labelProgress }
        withAnimation(new.phase.revealsPlaceholderSlowly(from: old.phase) ? motion.slowEffects : motion.fastEffects) {
            placeholderOpacity = new.placeholderOpacity
        }
        withAnimation(motion.fastEffects) { affixOpacity = new.affixOpacity }
        // A field that has just been disabled drops its indicator at once.
        withAnimation(new.isEnabled ? motion.fastSpatial : nil) { indicatorThickness = new.indicatorThickness }
    }
}

/// What a caller changes about a field, as against what typing in it does.
private struct ExpressiveTextFieldLook: Equatable {
    let isError: Bool
    let isEnabled: Bool
    let shape: ExpressiveCornerShape
    let label: Text?
    let supportingText: Text?
}

/// `InputPhase`: what the label and the placeholder follow.
enum ExpressiveTextFieldPhase: CaseIterable {
    case focused, unfocusedEmpty, unfocusedNotEmpty

    init(isFocused: Bool, isEmpty: Bool) {
        self = isFocused ? .focused : isEmpty ? .unfocusedEmpty : .unfocusedNotEmpty
    }

    /// `placeholderOpacity`'s transition spec. The placeholder comes in on the slow spring, behind
    /// the label that was in its place, and leaves on the fast one.
    func revealsPlaceholderSlowly(from old: ExpressiveTextFieldPhase) -> Bool {
        (old == .unfocusedEmpty && self == .focused) || (old == .unfocusedNotEmpty && self == .unfocusedEmpty)
    }
}

/// Where the animated parts of a field end up, and what decided it.
struct ExpressiveTextFieldTargets: Equatable {
    let phase: ExpressiveTextFieldPhase
    let isEnabled: Bool
    let labelProgress: CGFloat
    let placeholderOpacity: Double
    let affixOpacity: Double
    let indicatorThickness: CGFloat

    /// `expandsLabel` is `showExpandedLabel`: there is a label, and it lies over the text while the
    /// field is empty.
    init(
        phase: ExpressiveTextFieldPhase, expandsLabel: Bool, isEnabled: Bool = true,
        appearance: ExpressiveTextFieldAppearance = ExpressiveTextFieldAppearance()
    ) {
        let isExpanded = phase == .unfocusedEmpty && expandsLabel
        self.phase = phase
        self.isEnabled = isEnabled
        labelProgress = isExpanded ? 0 : 1
        placeholderOpacity = isExpanded || phase == .unfocusedNotEmpty ? 0 : 1
        affixOpacity = isExpanded ? 0 : 1
        indicatorThickness = phase == .focused && isEnabled
            ? appearance.focusedIndicatorThickness
            : appearance.indicatorThickness
    }
}

private struct ExpressiveTextFieldAnchors: PreferenceKey {
    struct Value {
        var container: Anchor<CGRect>?
        var label: Anchor<CGRect>?
    }

    static let defaultValue = Value()

    static func reduce(value: inout Value, nextValue: () -> Value) {
        let next = nextValue()
        value.container = value.container ?? next.container
        value.label = value.label ?? next.label
    }
}

/// `TextFieldDefaults.Container` and `OutlinedTextFieldDefaults.Container`: the fill, with a line
/// along its bottom edge or a border around it, and a gap where the label stands in the border.
private struct ExpressiveTextFieldContainer: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled

    let variant: ExpressiveTextFieldVariant
    let shape: ExpressiveCornerShape
    let fill: Color
    let indicator: Color
    let indicatorThickness: CGFloat
    let geometry: ExpressiveTextFieldGeometry
    let labelSize: CGSize

    var body: some View {
        // The colours are laid on through the shape, so that new corners do not come in on their spring.
        ZStack {
            Rectangle()
                .fill(fill)
                .animation(motion.fastEffects, value: fill)
                .clipShape(shape)
            Rectangle()
                .fill(indicator)
                .animation(isEnabled ? motion.fastEffects : nil, value: indicator)
                .mask {
                    switch variant {
                    case .filled:
                        Rectangle()
                            .frame(height: max(indicatorThickness, 0))
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .clipShape(shape)
                    case .outlined:
                        shape.strokeBorder(lineWidth: max(indicatorThickness, 0))
                    }
                }
        }
        .modifier(ExpressiveTextFieldCutout(geometry: geometry, labelSize: labelSize))
    }
}

/// `outlineCutout`: draws everything but the strip the label stands in.
private struct ExpressiveTextFieldCutout: ViewModifier, Animatable {
    @Environment(\.layoutDirection) private var layoutDirection

    var geometry: ExpressiveTextFieldGeometry
    let labelSize: CGSize

    var animatableData: CGFloat {
        get { geometry.labelProgress }
        set { geometry.labelProgress = newValue }
    }

    func body(content: Content) -> some View {
        if geometry.label == .cutout {
            content.mask {
                GeometryReader { proxy in
                    let gap = geometry.cutout(labelSize: labelSize, containerWidth: proxy.size.width)
                    Outside(gap: gap, isMirrored: layoutDirection == .rightToLeft)
                        .fill(style: FillStyle(eoFill: true, antialiased: false))
                }
            }
        } else {
            content
        }
    }

    private struct Outside: Shape {
        let gap: CGRect?
        let isMirrored: Bool

        func path(in rect: CGRect) -> Path {
            var path = Path(rect)
            guard var gap = gap?.intersection(rect), !gap.isEmpty else { return path }
            if isMirrored { gap.origin.x = rect.maxX - gap.maxX }
            path.addRect(gap)
            return path
        }

        @available(iOS 17.0, macOS 14.0, *)
        var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    }
}

/// Follows the focus of an input that nobody else does it for.
private struct ExpressiveTextFieldFocus: ViewModifier {
    let isFocused: FocusState<Bool>.Binding?

    func body(content: Content) -> some View {
        if let isFocused { content.focused(isFocused) } else { content }
    }
}

/// Focuses that input on a tap beside it. A field that is told about its focus leaves taps to whoever does.
private struct ExpressiveTextFieldTap: ViewModifier {
    let isFocused: FocusState<Bool>.Binding?

    func body(content: Content) -> some View {
        if let isFocused {
            content.contentShape(Rectangle()).onTapGesture { isFocused.wrappedValue = true }
        } else {
            content
        }
    }
}

/// Keeps the text of a field with next to no room off what is beside it. The platform ends a line that
/// is too long in an ellipsis, and draws all of it over its neighbours where not even that fits.
private struct ExpressiveTextFieldClip: Shape {
    let lineHeight: CGFloat

    func path(in rect: CGRect) -> Path {
        // The handles of a selection stand outside the text, so a field with room is left alone.
        Path(rect.insetBy(dx: rect.width < 3 * lineHeight ? 0 : -100, dy: -100))
    }
}

/// Starts the text where the field does. A platform field looks at what is typed in it instead, and
/// puts Latin letters at the far end of a right-to-left one, away from the label. Before iOS 26 there
/// is no asking it not to.
private struct ExpressiveTextFieldAlignment: ViewModifier {
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, *) {
            content.multilineTextAlignment(strategy: .layoutBased)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

// MARK: - Accessibility

/// Names the field from the words around it, and from the label itself if that is more than words.
private struct ExpressiveTextFieldSemantics<Label: View>: ViewModifier {
    let label: Label?
    let name: [Text?]
    let hint: [Text?]
    let isField: Bool
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if !isField {
            content.accessibilityLabeledPair(role: .content, id: ExpressiveTextFieldSlot.field, in: namespace)
        } else if let label {
            if #available(iOS 18.0, macOS 15.0, *) {
                content
                    .accessibilityLabel { _ in
                        label
                        if let name = joined(name) { name }
                    }
                    .accessibilityHint(joined(hint) ?? Text(verbatim: ""))
            } else {
                // No view can be a name yet. A name given here would be read in place of the label the
                // field is paired with, so the rest goes in the hint.
                content
                    .accessibilityHint(joined(name + hint) ?? Text(verbatim: ""))
                    .accessibilityLabeledPair(role: .content, id: ExpressiveTextFieldSlot.field, in: namespace)
            }
        } else {
            content
                .accessibilityLabel(joined(name) ?? Text(verbatim: ""))
                .accessibilityHint(joined(hint) ?? Text(verbatim: ""))
        }
    }

    private func joined(_ parts: [Text?]) -> Text? {
        let parts = parts.compactMap { $0 }
        guard let first = parts.first else { return nil }
        return parts.dropFirst().reduce(first) { Text("\($0), \($1)") }
    }
}

/// A label that is only words is read as part of the field. One that is more — with a button in it,
/// say — is an element of its own that the platform pairs with the field, and so is the label of an input
/// that is no field.
private struct ExpressiveTextFieldLabelSemantics: ViewModifier {
    let isReadWithTheField: Bool
    let error: Text?
    let words: Text?
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if isReadWithTheField {
            content.accessibilityHidden(true)
        } else if let words {
            pair(content.accessibilityLabel(error.map { Text("\(words), \($0)") } ?? words))
        } else {
            pair(content)
        }
    }

    private func pair<Label: View>(_ label: Label) -> some View {
        label.accessibilityLabeledPair(role: .label, id: ExpressiveTextFieldSlot.field, in: namespace)
    }
}

/// An input that is a single field, whatever it has been told to do since.
private protocol ExpressiveSingleField {}
extension TextField: ExpressiveSingleField {}
extension SecureField: ExpressiveSingleField {}
extension TextEditor: ExpressiveSingleField {}
extension ModifiedContent: ExpressiveSingleField where Content: ExpressiveSingleField {}

// MARK: - Text in the slots

/// Whether a slot was left empty: no builder, a nil `Text`, or an `if` that did not apply.
func expressiveIsEmpty<V: View>(_ slot: V) -> Bool {
    if slot is EmptyView { return true }
    return (slot as? ExpressiveOptionalView)?.isNil ?? false
}

private protocol ExpressiveOptionalView { var isNil: Bool { get } }

extension Optional: ExpressiveOptionalView where Wrapped: View {
    fileprivate var isNil: Bool { self == nil }
}

/// The `Text` a slot was given, if that is what it was given. The accessibility of a field is made
/// from these.
func expressiveText<V: View>(in slot: V) -> Text? {
    slot as? Text
}

/// The label, whose type runs from `bodyLarge` to `bodySmall` as it rises. Compose interpolates the
/// style and lays the text out again on every frame, and so does this: scaling a picture of it would
/// leave the small label with the weight and spacing of a large one.
private struct ExpressiveTextFieldLabelText<Content: View>: View, Animatable {
    @Environment(\.expressiveTypography) private var typography
    @ScaledMetric(relativeTo: .body) private var largeScale: CGFloat = 1
    @ScaledMetric(relativeTo: .footnote) private var smallScale: CGFloat = 1

    let content: Content
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let style = ExpressiveTextStyle.interpolate(
            typography.bodyLarge.scaled(by: largeScale), typography.bodySmall.scaled(by: smallScale), progress
        )
        let text = content
            .environment(\.expressiveTextFieldLabelProgress, progress)
            .font(style.font())
            .tracking(style.fontName == nil ? 0 : style.tracking)
            .lineSpacing(max(style.lineHeight - style.naturalLineHeight(), 0))
            .lineLimit(1...)
        if Content.self == Text.self || Content.self == Text?.self {
            ExpressiveLineBox(lineHeight: style.lineHeight) { text }
        } else {
            text
        }
    }
}

private struct ExpressiveTextFieldLabelProgressKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

public extension EnvironmentValues {
    /// How far the label of a text field has got: 0 while it lies over the text, 1 when it is out of
    /// the way. Compose's `TextFieldLabelScope.labelMinimizedProgress`, for something in a label that
    /// moves along with it. The spring takes it a little past 1. The type follows by itself.
    internal(set) var expressiveTextFieldLabelProgress: CGFloat {
        get { self[ExpressiveTextFieldLabelProgressKey.self] }
        set { self[ExpressiveTextFieldLabelProgressKey.self] = newValue }
    }
}

extension ExpressiveTextStyle {
    func scaled(by scale: CGFloat) -> ExpressiveTextStyle {
        var style = self
        style.size *= scale
        style.lineHeight *= scale
        style.tracking *= scale
        return style
    }

    /// `TextStyle.lerp`. The parts with nothing between them change half way.
    static func interpolate(
        _ start: ExpressiveTextStyle, _ end: ExpressiveTextStyle, _ fraction: CGFloat
    ) -> ExpressiveTextStyle {
        var style = fraction < 0.5 ? start : end
        style.size = max(expressiveInterpolate(start.size, end.size, fraction), 1)
        style.lineHeight = expressiveInterpolate(start.lineHeight, end.lineHeight, fraction)
        style.tracking = expressiveInterpolate(start.tracking, end.tracking, fraction)
        return style
    }
}
