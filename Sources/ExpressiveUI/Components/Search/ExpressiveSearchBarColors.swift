import SwiftUI

/// The colours of a search bar and of the view it opens. Compose's `SearchBarColors`.
///
/// Leave one out and it comes from the theme:
///
/// ```swift
/// var colors = ExpressiveSearchBarColors(container: .white)
/// colors.inputField.cursor = .orange
/// ```
public struct ExpressiveSearchBarColors: Equatable, Sendable {
    /// The bar, and the surface it grows into. `surfaceContainerHigh`.
    public var container: Color?
    /// What fades in behind the bar of a contained view, whose bar keeps `container`.
    /// `surfaceContainerLow`.
    public var containedBackground: Color?
    /// The line between the field and the results. `outline`.
    public var divider: Color?
    /// What is laid over the page behind a dropdown. `scrim` at 32%. With `.clear` there is none,
    /// and a touch beside the bar closes it as it lands instead of when it is lifted.
    public var scrim: Color?
    /// The text, the placeholder, the icons and the caret. The indicator and the label are not used.
    public var inputField: ExpressiveTextFieldColors

    public init(
        container: Color? = nil,
        containedBackground: Color? = nil,
        divider: Color? = nil,
        scrim: Color? = nil,
        inputField: ExpressiveTextFieldColors = ExpressiveTextFieldColors()
    ) {
        self.container = container
        self.containedBackground = containedBackground
        self.divider = divider
        self.scrim = scrim
        self.inputField = inputField
    }

    func resolvedContainer(in scheme: ExpressiveColors) -> Color { container ?? scheme.surfaceContainerHigh }

    func resolvedScrim(in scheme: ExpressiveColors) -> Color {
        scrim ?? scheme.scrim.opacity(ExpressiveSearchMetrics.scrimOpacity)
    }

    /// `SearchBarDefaults.inputFieldColors()`, over which comes what the caller asked for. It differs
    /// from a text field's in the leading icon, and in having no container and no line of its own.
    ///
    /// In a contained view the field is the bar, so there it does have the container, as in
    /// `containedColors(state:)`.
    func resolvedInputField(isContained: Bool, in scheme: ExpressiveColors) -> ExpressiveTextFieldColors {
        typealias States = ExpressiveTextFieldColors.States
        func fill(_ states: inout States, _ color: Color) {
            states = States(
                unfocused: states.unfocused ?? color, focused: states.focused ?? color,
                disabled: states.disabled ?? color, error: states.error ?? color
            )
        }
        var colors = inputField
        fill(&colors.container, isContained ? resolvedContainer(in: scheme) : .clear)
        colors.indicator = States(unfocused: .clear, focused: .clear, disabled: .clear, error: .clear)
        colors.leadingIcon.unfocused = colors.leadingIcon.unfocused ?? scheme.onSurface
        colors.leadingIcon.focused = colors.leadingIcon.focused ?? scheme.onSurface
        return colors
    }
}

/// The colours of an ``ExpressiveSearchAppBar``. Compose's `AppBarWithSearchColors`, without the
/// search bar's own, which that has already.
public struct ExpressiveSearchAppBarColors: Equatable, Sendable {
    /// The app bar while the page is at its top. `surface`.
    public var container: Color?
    /// The app bar with the page under it. `surfaceContainer`.
    public var scrolledContainer: Color?
    /// The search bar with the page under the app bar. `surfaceContainerHighest`.
    public var scrolledSearchBarContainer: Color?
    /// `onSurface`.
    public var navigationIcon: Color?
    /// `onSurfaceVariant`.
    public var actions: Color?

    public init(
        container: Color? = nil,
        scrolledContainer: Color? = nil,
        scrolledSearchBarContainer: Color? = nil,
        navigationIcon: Color? = nil,
        actions: Color? = nil
    ) {
        self.container = container
        self.scrolledContainer = scrolledContainer
        self.scrolledSearchBarContainer = scrolledSearchBarContainer
        self.navigationIcon = navigationIcon
        self.actions = actions
    }
}
