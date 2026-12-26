import SwiftUI

/// Where an ``ExpressiveSearchBar`` puts its results once it opens.
public enum ExpressiveSearchPresentation: Hashable, Sendable {
    /// The results open under the field, on one surface with it and as wide as the bar, over whatever
    /// is there. Compose's `ExpandedDockedSearchBar`, for a tablet or a desktop window.
    case docked
    /// The bar grows until it is the whole window, with the results under a line. Compose's
    /// `ExpandedFullScreenSearchBar`, for a phone.
    case fullScreen
    /// The whole window as well, but the field keeps the shape and the place of the bar, on a view
    /// that fades in behind it. Compose's `ExpandedFullScreenContainedSearchBar`, and the one
    /// Expressive goes with an app bar.
    case fullScreenContained
    /// The bar stays as it is and the results drop from under it, with a gap between and a scrim over
    /// the page. Compose's `ExpandedDockedSearchBarWithGap`.
    case dockedWithGap

    var isFullScreen: Bool { self == .fullScreen || self == .fullScreenContained }
}

/// Material 3's search bar, and the view of suggestions or results that it opens.
///
/// ```swift
/// @State private var query = ""
/// @State private var isSearching = false
///
/// ExpressiveSearchBar(text: $query, isExpanded: $isSearching) {
///     ForEach(suggestions(for: query), id: \.self) { suggestion in
///         Button(suggestion) {
///             query = suggestion
///             isSearching = false
///         }
///     }
/// }
/// ```
///
/// Closed it is a bar with a magnifying glass, and a tap anywhere on it opens the view. That takes
/// the keyboard, the magnifying glass becomes a back arrow, and `results` is shown under the field.
/// Where, is up to the ``ExpressiveSearchPresentation``. It is drawn over the window, so nothing on
/// the page moves.
///
/// Return submits the query and closes the view. What the query finds is the page's to show.
///
/// The bar takes the width it is offered, up to 720. Left to itself — `fixedSize(horizontal: true,
/// vertical: false)` — it is 360, and grows with its text.
///
/// At the top of a screen put it in an ``ExpressiveSearchAppBar``.
public struct ExpressiveSearchBar<Results: View, Trailing: View>: View {
    private let text: Binding<String>
    /// Nil for a field that is only that: it has nothing to open.
    private let isExpanded: Binding<Bool>?
    private let options: ExpressiveSearchFieldOptions
    private let view: ExpressiveSearchViewOptions
    private let onSubmit: (String) -> Void
    private let trailing: Trailing
    private let results: Results

    fileprivate init(
        text: Binding<String>,
        isExpanded: Binding<Bool>?,
        options: ExpressiveSearchFieldOptions,
        view: ExpressiveSearchViewOptions = ExpressiveSearchViewOptions(),
        onSubmit: @escaping (String) -> Void,
        trailing: Trailing,
        results: Results
    ) {
        self.text = text
        self.isExpanded = isExpanded
        self.options = options
        self.view = view
        self.onSubmit = onSubmit
        self.trailing = trailing
        self.results = results
    }

    public var body: some View {
        if let isExpanded {
            ExpressiveOpeningSearchBar(
                text: text, isExpanded: isExpanded, options: options, view: view,
                onSubmit: onSubmit, trailing: trailing, results: results
            )
        } else {
            ExpressiveSearchInputField(
                text: text, options: options, role: .inPlace, onSubmit: onSubmit, trailing: trailing
            )
            .modifier(ExpressiveSearchBarSurface(options: options, elevation: view.elevation))
        }
    }
}

public extension ExpressiveSearchBar {
    /// A search bar with something in its trailing slot.
    ///
    /// - Parameters:
    ///   - text: The query. Read it to choose the `results`.
    ///   - isExpanded: Whether the view is open. Yours to set, so that a suggestion can close it and
    ///     something other than the bar can open it. A bar that is made with it true starts out open.
    ///     To open or close it without the animation, set it in a transaction that has
    ///     `disablesAnimations`. Compose's `SearchBarState.targetValue`.
    ///   - placeholder: What stands in the field while it is empty. Material asks for what is
    ///     searched: "Search songs" rather than "Search".
    ///   - presentation: See ``ExpressiveSearchPresentation``.
    ///   - tableHeight: The height of docked results. Nil is Material's: as tall as they are, but no
    ///     less than 240 with the field, and no more than two thirds of the window, or half of it
    ///     with a gap. They scroll if there is more.
    ///   - showsClearButton: Whether there is a button to empty the field while there is text in it.
    ///   - collapsesOnSubmit: Whether the view closes when the query is submitted. False leaves that
    ///     to `onSubmit`, as Compose does.
    ///   - progress: Told how far open the view is, from 0 to 1, on every frame while it moves.
    ///     Compose's `SearchBarState.progress`, for something on the page that goes along with it.
    ///   - onSubmit: The search itself. Called on return.
    ///   - trailing: The end of the field, after the clear button. A button in it is an icon button.
    ///   - results: What the view shows, from the leading edge and with nothing between. It is
    ///     scrolled for you.
    init(
        text: Binding<String>,
        isExpanded: Binding<Bool>,
        placeholder: LocalizedStringKey = "Search",
        presentation: ExpressiveSearchPresentation = .fullScreen,
        tableHeight: CGFloat? = nil,
        showsClearButton: Bool = true,
        collapsesOnSubmit: Bool = true,
        colors: ExpressiveSearchBarColors = ExpressiveSearchBarColors(),
        labels: ExpressiveSearchBarLabels = ExpressiveSearchBarLabels(),
        progress: Binding<Double>? = nil,
        onSubmit: @escaping (String) -> Void = { _ in },
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder results: () -> Results
    ) {
        self.init(
            text: text,
            isExpanded: isExpanded,
            options: ExpressiveSearchFieldOptions(
                placeholder: placeholder == "" ? nil : Text(placeholder),
                showsClearButton: showsClearButton, colors: colors,
                isContained: presentation == .fullScreenContained, labels: labels
            ),
            view: ExpressiveSearchViewOptions(
                presentation: presentation, tableHeight: tableHeight,
                collapsesOnSubmit: collapsesOnSubmit, progress: progress
            ),
            onSubmit: onSubmit,
            trailing: trailing(),
            results: results()
        )
    }

    /// A search bar with every slot and measure Compose's has.
    ///
    /// - Parameters:
    ///   - tableHeight: See the other initialiser, for this and what is not listed here.
    ///   - isReadOnly: The query can be selected and copied, but not typed.
    ///   - lineLimits: One line, unless you say otherwise.
    ///   - textStyle: The role the query is set in.
    ///   - shape: The corners of the closed bar. Fully round unless you say otherwise.
    ///   - dockedShape: The corners of the surface a `.docked` view opens on. Nil is `extraLarge`.
    ///   - dropdownShape: The corners of the results in a `.dockedWithGap` view.
    ///   - dropdownGap: How far under the bar those results are.
    ///   - elevation: How far the bar and its view stand off the page. Material has them flat.
    ///   - placeholder: A string that is only known at run time is `Text(verbatim: name)`.
    ///   - prefix: In front of the query, and `suffix` after it.
    ///   - leadingIcon: The start of the field, given whether the view is open. It takes the place of
    ///     the back arrow too, so it should have a way to close the view.
    init<LeadingIcon: View>(
        text: Binding<String>,
        isExpanded: Binding<Bool>,
        presentation: ExpressiveSearchPresentation = .fullScreen,
        tableHeight: CGFloat? = nil,
        isReadOnly: Bool = false,
        lineLimits: ExpressiveTextFieldLineLimits = .singleLine,
        textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> = \.bodyLarge,
        shape: ExpressiveCornerShape = ExpressiveCornerShape(.full),
        dockedShape: ExpressiveCornerShape? = nil,
        dropdownShape: ExpressiveCornerShape = ExpressiveCornerShape(12),
        dropdownGap: CGFloat = 2,
        elevation: ExpressiveElevation = .level0,
        showsClearButton: Bool = true,
        collapsesOnSubmit: Bool = true,
        colors: ExpressiveSearchBarColors = ExpressiveSearchBarColors(),
        labels: ExpressiveSearchBarLabels = ExpressiveSearchBarLabels(),
        progress: Binding<Double>? = nil,
        onSubmit: @escaping (String) -> Void = { _ in },
        placeholder: Text? = nil,
        prefix: Text? = nil,
        suffix: Text? = nil,
        @ViewBuilder leadingIcon: @escaping (_ isExpanded: Bool) -> LeadingIcon,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder results: () -> Results
    ) {
        self.init(
            text: text,
            isExpanded: isExpanded,
            options: ExpressiveSearchFieldOptions(
                placeholder: placeholder, prefix: prefix, suffix: suffix, isReadOnly: isReadOnly,
                lineLimits: lineLimits, textStyle: textStyle, shape: shape, showsClearButton: showsClearButton,
                colors: colors, isContained: presentation == .fullScreenContained, labels: labels,
                leadingIcon: { AnyView(leadingIcon($0)) }
            ),
            view: ExpressiveSearchViewOptions(
                presentation: presentation, tableHeight: tableHeight, dockedShape: dockedShape,
                dropdownShape: dropdownShape, dropdownGap: dropdownGap, elevation: elevation,
                collapsesOnSubmit: collapsesOnSubmit, progress: progress
            ),
            onSubmit: onSubmit,
            trailing: trailing(),
            results: results()
        )
    }
}

public extension ExpressiveSearchBar where Trailing == EmptyView {
    /// A search bar with nothing in its trailing slot. See the other initialisers for the parameters.
    init(
        text: Binding<String>,
        isExpanded: Binding<Bool>,
        placeholder: LocalizedStringKey = "Search",
        presentation: ExpressiveSearchPresentation = .fullScreen,
        tableHeight: CGFloat? = nil,
        showsClearButton: Bool = true,
        collapsesOnSubmit: Bool = true,
        colors: ExpressiveSearchBarColors = ExpressiveSearchBarColors(),
        labels: ExpressiveSearchBarLabels = ExpressiveSearchBarLabels(),
        progress: Binding<Double>? = nil,
        onSubmit: @escaping (String) -> Void = { _ in },
        @ViewBuilder results: () -> Results
    ) {
        self.init(
            text: text,
            isExpanded: isExpanded,
            placeholder: placeholder,
            presentation: presentation,
            tableHeight: tableHeight,
            showsClearButton: showsClearButton,
            collapsesOnSubmit: collapsesOnSubmit,
            colors: colors,
            labels: labels,
            progress: progress,
            onSubmit: onSubmit,
            trailing: { EmptyView() },
            results: results
        )
    }
}

public extension ExpressiveSearchBar where Results == EmptyView {
    /// A search field with nothing to open: it is typed in where it stands, for a page that filters a
    /// list it is already showing.
    ///
    /// ```swift
    /// ExpressiveSearchBar(text: $filter, placeholder: "Search songs")
    /// ```
    init(
        text: Binding<String>,
        placeholder: LocalizedStringKey = "Search",
        showsClearButton: Bool = true,
        colors: ExpressiveSearchBarColors = ExpressiveSearchBarColors(),
        labels: ExpressiveSearchBarLabels = ExpressiveSearchBarLabels(),
        onSubmit: @escaping (String) -> Void = { _ in },
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.init(
            text: text,
            isExpanded: nil,
            options: ExpressiveSearchFieldOptions(
                placeholder: placeholder == "" ? nil : Text(placeholder),
                showsClearButton: showsClearButton, colors: colors, labels: labels
            ),
            onSubmit: onSubmit,
            trailing: trailing(),
            results: EmptyView()
        )
    }
}

public extension ExpressiveSearchBar where Results == EmptyView, Trailing == EmptyView {
    /// A search field with nothing to open, and nothing in its trailing slot.
    init(
        text: Binding<String>,
        placeholder: LocalizedStringKey = "Search",
        showsClearButton: Bool = true,
        colors: ExpressiveSearchBarColors = ExpressiveSearchBarColors(),
        labels: ExpressiveSearchBarLabels = ExpressiveSearchBarLabels(),
        onSubmit: @escaping (String) -> Void = { _ in }
    ) {
        self.init(
            text: text, placeholder: placeholder, showsClearButton: showsClearButton,
            colors: colors, labels: labels, onSubmit: onSubmit, trailing: { EmptyView() }
        )
    }
}

// MARK: - The closed bar

/// The bar, and the view it presents over the window.
private struct ExpressiveOpeningSearchBar<Trailing: View, Results: View>: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.expressiveSearchAppBar) private var appBar

    let text: Binding<String>
    let isExpanded: Binding<Bool>
    let options: ExpressiveSearchFieldOptions
    let view: ExpressiveSearchViewOptions
    let onSubmit: (String) -> Void
    let trailing: Trailing
    let results: Results

    /// `SearchBarState.isExpanded`: from when the view is first seen until it has gone, which is some
    /// time after `isExpanded` says it should go.
    @State private var isOpen = false
    /// `rememberSearchBarState(initialValue = Expanded)`: true until it has been closed once.
    @State private var wasMadeOpen: Bool

    init(
        text: Binding<String>, isExpanded: Binding<Bool>, options: ExpressiveSearchFieldOptions,
        view: ExpressiveSearchViewOptions, onSubmit: @escaping (String) -> Void, trailing: Trailing, results: Results
    ) {
        self.text = text
        self.isExpanded = isExpanded
        self.options = options
        self.view = view
        self.onSubmit = onSubmit
        self.trailing = trailing
        self.results = results
        _wasMadeOpen = State(initialValue: isExpanded.wrappedValue)
    }

    var body: some View {
        // Compose hides the bar of an app bar while a full-screen view closes over it. A contained
        // one fades, and there would be two bars to be seen through it.
        let isHidden = appBar != nil && view.presentation.isFullScreen && isOpen && !isExpanded.wrappedValue

        ExpressiveSearchInputField(
            text: text, options: options, role: .bar(isOpen: isOpen, open: { set(true) }),
            onSubmit: { _ in }, trailing: trailing
        )
        .modifier(ExpressiveSearchBarSurface(options: options, elevation: view.elevation))
        .opacity(isHidden ? 0 : 1)
        .animation(nil, value: isHidden)
        .onChange(of: isExpanded.wrappedValue) { if !$0 { wasMadeOpen = false } }
        .expressivePresentation(
            isPresented: isExpanded,
            exitDuration: view.presentation.closing(in: motion).arrivalTime(
                tolerance: ExpressiveSearchMetrics.arrivalTolerance
            ) + 0.1,
            // `enabled` is the input field's in Compose. A view that is open when its bar is disabled can
            // still be closed, and a full-screen one has no other way out on a phone.
            staysEnabled: true,
            onDismissRequest: { set(false) }
        ) {
            ExpressiveSearchView(
                view: view, options: options, startsOpen: wasMadeOpen, isOpen: $isOpen, close: { set(false) }
            ) { isLeaving in
                ExpressiveSearchInputField(
                    text: text, options: options, role: .view(isLeaving: isLeaving, close: { set(false) }),
                    onSubmit: submit, trailing: trailing
                )
                .disabled(!isEnabled)
            } results: {
                results.disabled(!isEnabled)
            }
        }
    }

    private func set(_ value: Bool) {
        if isExpanded.wrappedValue != value { isExpanded.wrappedValue = value }
    }

    private func submit(_ query: String) {
        if view.collapsesOnSubmit { set(false) }
        onSubmit(query)
    }
}

/// The container a bar is drawn on, and its width.
private struct ExpressiveSearchBarSurface: ViewModifier {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveSearchAppBar) private var appBar

    let options: ExpressiveSearchFieldOptions
    let elevation: ExpressiveElevation

    func body(content: Content) -> some View {
        ExpressiveSearchBarWidth(hugs: appBar != nil) {
            content.background {
                options.shape
                    .fill(appBar?.barContainer ?? options.colors.resolvedContainer(in: scheme))
                    .expressiveElevation(elevation)
            }
        }
    }
}

/// What an ``ExpressiveSearchAppBar`` tells the bar in it.
struct ExpressiveSearchAppBarContext: Equatable {
    /// The bar's container once the page is under the app bar. Nil until then.
    var barContainer: Color?
}

private struct ExpressiveSearchAppBarContextKey: EnvironmentKey {
    static let defaultValue: ExpressiveSearchAppBarContext? = nil
}

extension EnvironmentValues {
    /// Nil for a search bar that is not in an app bar.
    var expressiveSearchAppBar: ExpressiveSearchAppBarContext? {
        get { self[ExpressiveSearchAppBarContextKey.self] }
        set { self[ExpressiveSearchAppBarContextKey.self] = newValue }
    }
}
