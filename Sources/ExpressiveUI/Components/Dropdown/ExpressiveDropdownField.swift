import SwiftUI

/// A text field that is filled in from a menu. Compose's exposed dropdown menu, made as Material's
/// samples make it.
///
/// ```swift
/// ExpressiveDropdownField("Size", selection: $size, options: ["Small", "Medium", "Large"])
///
/// ExpressiveDropdownField("Country", selection: $country, options: countries) { $0.name }
/// ```
///
/// Given a text and not a selection, the field can be typed in, and the menu offers what matches:
///
/// ```swift
/// ExpressiveDropdownField("City", text: $city, options: cities)
/// ```
///
/// The options are only suggestions then. Whatever is typed stays.
///
/// The field is an ``ExpressiveTextField``, as wide as it is offered. For icons in the menu, options that
/// are disabled or a field with more to it, put one together with
/// ``SwiftUI/View/expressiveExposedDropdownMenu(isExpanded:isEditable:isMenuEnabled:matchesFieldWidth:maxHeight:labels:elevation:colors:shape:borderColor:borderWidth:initialItem:items:)``.
public struct ExpressiveDropdownField<Option: Hashable, LeadingIcon: View>: View {
    private enum Content {
        case selection(Binding<Option?>, title: (Option) -> String)
        case text(Binding<String>, filter: ExpressiveDropdownFilter)
    }

    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveCorners) private var corners
    /// Whether the menu has been asked for. With nothing to offer it stays shut, and comes back if
    /// there is something again.
    @State private var isExpanded = false

    private let content: Content
    private let options: [Option]
    private let label: LocalizedStringKey?
    private let variant: ExpressiveTextFieldVariant
    private let labelPosition: ExpressiveTextFieldLabelPosition?
    private let placeholder: LocalizedStringKey?
    private let supportingText: LocalizedStringKey?
    private let isError: Bool
    private let errorMessage: LocalizedStringResource
    private let shape: ExpressiveCornerShape?
    private let colors: ExpressiveTextFieldColors
    private let menuColors: ExpressiveMenuColors
    private let menuMaxHeight: CGFloat?
    private let labels: ExpressiveDropdownLabels
    private let leadingIcon: LeadingIcon

    /// A field to choose one of `options` with, and nothing else. `ExposedDropdownMenuSample`.
    ///
    /// - Parameters:
    ///   - selection: The option that is chosen. The field is empty while it is nil.
    ///   - isError: draws the field in the error colours and tells assistive technology.
    ///   - errorMessage: what is wrong, for VoiceOver. It is not drawn: put it in `supportingText`
    ///     too if it should be.
    ///   - shape: The field's. Nil is Material's.
    ///   - colors: The field's.
    ///   - menuColors: `.standard`, `.vibrant`, or either with some of its colours changed.
    ///   - menuMaxHeight: The height the menu scrolls at. Nil is as much as there is room for.
    ///   - labels: The words assistive technology is given.
    ///   - title: What an option is called. Left out, it is whatever the option prints as, which is right
    ///     for a string or a number. `String(localized:)` makes one that is translated.
    public init(
        _ label: LocalizedStringKey? = nil,
        selection: Binding<Option?>,
        options: [Option],
        variant: ExpressiveTextFieldVariant = .filled,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        placeholder: LocalizedStringKey? = nil,
        supportingText: LocalizedStringKey? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTextFieldColors = ExpressiveTextFieldColors(),
        menuColors: ExpressiveMenuColors = .standard,
        menuMaxHeight: CGFloat? = nil,
        labels: ExpressiveDropdownLabels = ExpressiveDropdownLabels(),
        title: @escaping (Option) -> String = { String(describing: $0) },
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() }
    ) {
        content = .selection(selection, title: title)
        self.options = options
        self.label = label
        self.variant = variant
        self.labelPosition = labelPosition
        self.placeholder = placeholder
        self.supportingText = supportingText
        self.isError = isError
        self.errorMessage = errorMessage
        self.shape = shape
        self.colors = colors
        self.menuColors = menuColors
        self.menuMaxHeight = menuMaxHeight
        self.labels = labels
        self.leadingIcon = leadingIcon()
    }

    /// The same for something that always has a value.
    ///
    /// Not where the other will do: an optional value is a value too, and one that is nil would be put in
    /// the field as "nil".
    @_disfavoredOverload
    public init(
        _ label: LocalizedStringKey? = nil,
        selection: Binding<Option>,
        options: [Option],
        variant: ExpressiveTextFieldVariant = .filled,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        supportingText: LocalizedStringKey? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTextFieldColors = ExpressiveTextFieldColors(),
        menuColors: ExpressiveMenuColors = .standard,
        menuMaxHeight: CGFloat? = nil,
        labels: ExpressiveDropdownLabels = ExpressiveDropdownLabels(),
        title: @escaping (Option) -> String = { String(describing: $0) },
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() }
    ) {
        self.init(
            label,
            selection: Binding<Option?>(
                get: { selection.wrappedValue },
                set: { if let option = $0 { selection.wrappedValue = option } }
            ),
            options: options, variant: variant, labelPosition: labelPosition,
            supportingText: supportingText, isError: isError, errorMessage: errorMessage, shape: shape,
            colors: colors, menuColors: menuColors, menuMaxHeight: menuMaxHeight, labels: labels,
            title: title, leadingIcon: leadingIcon
        )
    }

    /// A field to type in, with a menu of what might be meant. `EditableExposedDropdownMenuSample`.
    ///
    /// The menu opens when the field is tapped, and not because something is typed.
    ///
    /// - Parameters:
    ///   - filter: Which options are offered for what has been typed.
    ///   - menuMaxHeight: The height the menu scrolls at. 280 is the sample's.
    public init(
        _ label: LocalizedStringKey? = nil,
        text: Binding<String>,
        options: [String],
        filter: ExpressiveDropdownFilter = .subsequence,
        variant: ExpressiveTextFieldVariant = .filled,
        labelPosition: ExpressiveTextFieldLabelPosition? = nil,
        placeholder: LocalizedStringKey? = nil,
        supportingText: LocalizedStringKey? = nil,
        isError: Bool = false,
        errorMessage: LocalizedStringResource = "Invalid input",
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTextFieldColors = ExpressiveTextFieldColors(),
        menuColors: ExpressiveMenuColors = .standard,
        menuMaxHeight: CGFloat? = 280,
        labels: ExpressiveDropdownLabels = ExpressiveDropdownLabels(),
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() }
    ) where Option == String {
        content = .text(text, filter: filter)
        self.options = options
        self.label = label
        self.variant = variant
        self.labelPosition = labelPosition
        self.placeholder = placeholder
        self.supportingText = supportingText
        self.isError = isError
        self.errorMessage = errorMessage
        self.shape = shape
        self.colors = colors
        self.menuColors = menuColors
        self.menuMaxHeight = menuMaxHeight
        self.labels = labels
        self.leadingIcon = leadingIcon()
    }

    public var body: some View {
        switch content {
        case let .selection(selection, title):
            field(text: .constant(selection.wrappedValue.map(title) ?? ""), isReadOnly: true)
                .expressiveExposedDropdownMenu(
                    isExpanded: isOpen(offering: options.count),
                    maxHeight: menuMaxHeight,
                    labels: labels,
                    // `groupStandardContainerColor` and `standaloneGroupShape`.
                    colors: menuColors.asGroup(in: scheme),
                    shape: ExpressiveCornerShape(corners.large),
                    items: options.map { option in
                        ExpressiveMenuItem("", isSelected: option == selection.wrappedValue) {
                            selection.wrappedValue = option
                        }
                        .labelContent { Text(verbatim: title(option)).expressiveTextStyle(\.bodyLarge) }
                    }
                )
        case let .text(text, filter):
            let labels = options.compactMap { option in
                (filter.label(for: "\(option)", matching: text.wrappedValue)).map { (option, $0) }
            }
            field(text: text, isReadOnly: false)
                .expressiveExposedDropdownMenu(
                    isExpanded: isOpen(offering: labels.count),
                    isEditable: true,
                    maxHeight: menuMaxHeight,
                    labels: self.labels,
                    colors: menuColors,
                    items: labels.map { option, label in
                        ExpressiveMenuItem("") { text.wrappedValue = "\(option)" }
                            .labelContent { Text(label).expressiveTextStyle(\.bodyLarge) }
                    }
                )
        }
    }

    private func isOpen(offering count: Int) -> Binding<Bool> {
        Binding(get: { isExpanded && count > 0 }, set: { isExpanded = $0 })
    }

    private func field(text: Binding<String>, isReadOnly: Bool) -> some View {
        ExpressiveTextField(
            label, text: text, variant: variant, labelPosition: labelPosition, placeholder: placeholder,
            supportingText: supportingText, isError: isError, errorMessage: errorMessage,
            isReadOnly: isReadOnly, shape: shape, colors: colors
        ) {
            leadingIcon
        } trailingIcon: {
            ExpressiveDropdownIcon()
        }
    }
}

private extension ExpressiveMenuColors {
    /// The card in the colour of a segmented group, which is what the items on it are made for.
    func asGroup(in scheme: ExpressiveColors) -> ExpressiveMenuColors {
        var colors = self
        colors.container = container(in: scheme, baseline: scheme.surfaceContainerLow)
        return colors
    }
}
