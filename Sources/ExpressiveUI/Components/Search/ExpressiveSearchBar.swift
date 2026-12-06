import SwiftUI

/// Where an ``ExpressiveSearchBar`` puts its results once it expands.
public enum ExpressiveSearchPresentation: Hashable, Sendable {
    /// The results drop below the input field, inside the bar's own surface, which grows to hold
    /// them. Compose's `ExpandedDockedSearchBar` — what the spec asks for on a tablet or a desktop
    /// window, where a search view across the whole screen would be far more room than a list of
    /// suggestions needs.
    case docked
    /// The bar hands the screen over to the search view: the input field moves to the top, its
    /// leading icon becomes a back arrow, and the results fill everything under it. Compose's
    /// `ExpandedFullScreenSearchBar`, and Material's phone behaviour.
    case fullScreen
}

/// `SearchBarTokens`, and the two sizes `SearchBar.kt` keeps as private constants.
enum ExpressiveSearchMetrics {
    /// `SearchBarTokens.ContainerHeight`.
    static let inputFieldHeight: CGFloat = 56
    /// `SearchBarTokens.ContainerShape` — corner full, which at 56pt tall is a capsule.
    static let cornerRadius: CGFloat = 28
    /// `SearchBarHorizontalPadding`.
    static let horizontalPadding: CGFloat = 16
    /// `SearchBarTokens.LeadingIconSize` / `TrailingIconSize`.
    static let iconSize: CGFloat = 24
    /// `SearchBarIconToTextPadding`.
    static let iconToText: CGFloat = 16
    /// `SearchBarDividerHeight`.
    static let dividerHeight: CGFloat = 1
    /// `DockedExpandedTableMinHeight`.
    static let dockedTableHeight: CGFloat = 240
    /// `bodyLarge`, which is what a search field's text and its placeholder are both set in.
    static let textSize: CGFloat = 16

    /// How tall the docked surface stands while it is expanded: the input field it keeps, the rule
    /// under it, and the table.
    ///
    /// Compose caps the table at two thirds of the window and floors it at 240dp. A SwiftUI view
    /// cannot ask how tall the window is without a `GeometryReader` wrapped around the call site,
    /// so the table is given a definite height instead, defaulting to that floor.
    static func dockedSurfaceHeight(tableHeight: CGFloat) -> CGFloat {
        inputFieldHeight + dividerHeight + max(0, tableHeight)
    }
}

/// Material 3's search bar: a capsule that takes a query, and the search view it expands into.
///
/// ```swift
/// @State private var query = ""
/// @State private var searching = false
///
/// ExpressiveSearchBar(text: $query, isExpanded: $searching) {
///     ForEach(suggestions(for: query), id: \.self) { suggestion in
///         Button(suggestion) {
///             query = suggestion
///             searching = false
///         }
///     }
/// } 
/// ```
///
/// Collapsed it is a 56pt capsule with a magnifying glass, and it does not take the keyboard: a tap
/// expands it, which is Compose's collapsed input field being `readOnly`. Expanded it takes focus,
/// its leading icon becomes a back arrow, and the `results` builder is what fills the search view —
/// suggestions, recent queries, or results as you type, whichever the screen has.
///
/// Where those results go is ``ExpressiveSearchPresentation``: `.fullScreen` is Material's phone
/// behaviour and `.docked` drops them below the bar instead.
///
/// `onSubmit` is the search itself. It fires on return and the bar collapses, so the query's own
/// results are the page's business rather than the search view's — which is the split the spec
/// draws, and why this view reports a query rather than owning one.
///
/// Without a `results` builder the bar is a plain docked search field: it takes the keyboard where
/// it stands, never expands, and needs no `isExpanded` to bind.
///
/// Place it at the top of the screen it searches, as a top inset, so the page scrolls under it:
///
/// ```swift
/// content
///     .safeAreaInset(edge: .top) {
///         ExpressiveSearchBar(text: $query, isExpanded: $searching) { ... }
///             .padding(.horizontal, 16)
///     }
/// ```
public struct ExpressiveSearchBar<Results: View, Trailing: View>: View {
    @Environment(\.expressiveColors) private var colors

    private let text: Binding<String>
    /// Nil is the plain-field case: there is no search view to show, so there is nothing to expand.
    private let isExpanded: Binding<Bool>?
    private let placeholder: LocalizedStringKey
    private let presentation: ExpressiveSearchPresentation
    private let tableHeight: CGFloat
    private let onSubmit: (String) -> Void
    private let trailing: Trailing
    private let results: Results

    /// - Parameters:
    ///   - text: The query. Read it to filter what `results` draws.
    ///   - isExpanded: Whether the search view is up. Yours to set, so a result that is tapped can
    ///     put it away — and so the bar can be opened by something other than itself.
    ///   - placeholder: What stands in the field while the query is empty. Material asks for a verb
    ///     and a noun — "Search songs" rather than "Search".
    ///   - presentation: `.fullScreen` is the phone behaviour; `.docked` keeps the results under the
    ///     bar. See ``ExpressiveSearchPresentation``.
    ///   - tableHeight: How tall the docked table stands. 240 is `DockedExpandedTableMinHeight`.
    ///     Ignored when `.fullScreen`.
    ///   - onSubmit: The search. Fires on return, after which the bar collapses.
    ///   - trailing: Drawn at the end of the field, after the clear button — Material's trailing
    ///     slot, which is where an avatar or a voice-search button goes.
    ///   - results: The search view's content. It is scrolled for you.
    public init(
        text: Binding<String>,
        isExpanded: Binding<Bool>,
        placeholder: LocalizedStringKey = "Search",
        presentation: ExpressiveSearchPresentation = .fullScreen,
        tableHeight: CGFloat = 240,
        onSubmit: @escaping (String) -> Void = { _ in },
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder results: () -> Results
    ) {
        self.text = text
        self.isExpanded = isExpanded
        self.placeholder = placeholder
        self.presentation = presentation
        self.tableHeight = tableHeight
        self.onSubmit = onSubmit
        self.trailing = trailing()
        self.results = results()
    }

    public var body: some View {
        surface
            .modifier(
                FullScreenSearchView(
                    isPresented: fullScreenBinding,
                    text: text,
                    placeholder: placeholder,
                    onSubmit: onSubmit,
                    trailing: trailing,
                    results: results
                )
            )
    }

    private var expanded: Bool { isExpanded?.wrappedValue ?? false }
    /// The docked table is the only thing that changes this view's own size; the full-screen search
    /// view is presented over the screen, and the bar it left behind stays a capsule.
    private var showsTable: Bool { expanded && presentation == .docked }

    private var surface: some View {
        VStack(spacing: 0) {
            SearchInputField(
                text: text,
                placeholder: placeholder,
                isEditable: expanded || isExpanded == nil,
                showsBackButton: showsTable,
                autofocus: showsTable,
                onTap: { setExpanded(true) },
                onBack: { setExpanded(false) },
                onSubmit: { query in
                    setExpanded(false)
                    onSubmit(query)
                },
                trailing: trailing
            )

            if showsTable {
                Rectangle()
                    .fill(colors.outlineVariant)
                    .frame(height: ExpressiveSearchMetrics.dividerHeight)
                ScrollView {
                    results
                }
                .frame(height: tableHeight)
            }
        }
        .frame(maxWidth: .infinity)
        .background {
            // `SearchBarDefaults.TonalElevation` is level 0: the bar is not tinted up from the
            // surface, it is painted on a container token that is already a step above it. The
            // shadow is level 0 too while the bar is a bar, and the spec's level 3 once it is a
            // search view — a docked table floats over the page, and a page it does not cover is
            // the one thing that can show it is floating.
            RoundedRectangle(cornerRadius: ExpressiveSearchMetrics.cornerRadius, style: .continuous)
                .fill(colors.surfaceContainerHigh)
                .expressiveElevation(showsTable ? .level3 : .level0)
        }
        .clipShape(RoundedRectangle(cornerRadius: ExpressiveSearchMetrics.cornerRadius, style: .continuous))
        // The surface grows on the spatial spring, so the table arrives with the overshoot every
        // other Expressive component has, while the rule and the results inside it only fade.
        .animation(ExpressiveMotion.defaultSpatial, value: showsTable)
    }

    private func setExpanded(_ value: Bool) {
        guard let isExpanded, isExpanded.wrappedValue != value else { return }
        guard presentation == .docked else {
            // A cover or a sheet runs its own arrival. Handed a spring as well, it spends it on the
            // first layout of everything inside it — every child animating from where it was
            // placed before the surface had a size, which reads as the contents flying in from a
            // corner. The docked surface is the only one whose growth is this view's to animate.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                isExpanded.wrappedValue = value
            }
            return
        }
        withAnimation(ExpressiveMotion.defaultSpatial) {
            isExpanded.wrappedValue = value
        }
    }

    /// Reads false for a docked bar, so the cover is never the one presenting it.
    private var fullScreenBinding: Binding<Bool> {
        Binding(
            get: { presentation == .fullScreen && expanded },
            set: { newValue in
                guard presentation == .fullScreen else { return }
                isExpanded?.wrappedValue = newValue
            }
        )
    }
}

public extension ExpressiveSearchBar where Trailing == EmptyView {
    /// A search bar with nothing in its trailing slot.
    init(
        text: Binding<String>,
        isExpanded: Binding<Bool>,
        placeholder: LocalizedStringKey = "Search",
        presentation: ExpressiveSearchPresentation = .fullScreen,
        tableHeight: CGFloat = 240,
        onSubmit: @escaping (String) -> Void = { _ in },
        @ViewBuilder results: () -> Results
    ) {
        self.init(
            text: text,
            isExpanded: isExpanded,
            placeholder: placeholder,
            presentation: presentation,
            tableHeight: tableHeight,
            onSubmit: onSubmit,
            trailing: { EmptyView() },
            results: results
        )
    }
}

public extension ExpressiveSearchBar where Results == EmptyView {
    /// The plain docked search field: the capsule and nothing else.
    ///
    /// It takes the keyboard where it stands and never expands, which is the right shape for a
    /// screen that filters a list it is already showing.
    ///
    /// ```swift
    /// ExpressiveSearchBar(text: $filter, placeholder: "Search songs")
    /// ```
    init(
        text: Binding<String>,
        placeholder: LocalizedStringKey = "Search",
        onSubmit: @escaping (String) -> Void = { _ in },
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.text = text
        self.isExpanded = nil
        self.placeholder = placeholder
        self.presentation = .docked
        self.tableHeight = 0
        self.onSubmit = onSubmit
        self.trailing = trailing()
        self.results = EmptyView()
    }
}

public extension ExpressiveSearchBar where Results == EmptyView, Trailing == EmptyView {
    /// The plain docked search field, with nothing in its trailing slot.
    init(
        text: Binding<String>,
        placeholder: LocalizedStringKey = "Search",
        onSubmit: @escaping (String) -> Void = { _ in }
    ) {
        self.init(text: text, placeholder: placeholder, onSubmit: onSubmit, trailing: { EmptyView() })
    }
}

// MARK: - The input field

/// `SearchBarDefaults.InputField`: the 56pt row of leading icon, query, and trailing content that
/// both the bar and the search view are built around.
private struct SearchInputField<Trailing: View>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var focused: Bool

    let text: Binding<String>
    let placeholder: LocalizedStringKey
    /// False is Compose's `readOnly` collapsed field: the row shows the query but will not take the
    /// keyboard, because a tap on it is a tap on the bar and the bar's job is to expand.
    let isEditable: Bool
    let showsBackButton: Bool
    let autofocus: Bool
    let onTap: () -> Void
    let onBack: () -> Void
    let onSubmit: (String) -> Void
    let trailing: Trailing

    var body: some View {
        HStack(spacing: ExpressiveSearchMetrics.iconToText) {
            leadingIcon
            query
            if !text.wrappedValue.isEmpty {
                clearButton
            }
            trailing
                .font(.system(size: ExpressiveSearchMetrics.iconSize * 0.8))
                .foregroundStyle(iconColor)
        }
        .padding(.horizontal, ExpressiveSearchMetrics.horizontalPadding)
        .frame(height: ExpressiveSearchMetrics.inputFieldHeight)
        // The whole collapsed bar is the tap target, icon and padding included, rather than the
        // query alone. The buttons in the row keep their own taps: a `Button` takes a tap before
        // the gesture on the view it sits in, so clearing a collapsed bar clears it instead of
        // expanding it.
        .contentShape(Rectangle())
        .modifier(TapToExpand(isActive: !isEditable, action: onTap))
        .onChange(of: autofocus) { shouldFocus in
            // The search view arrives focused, and the bar it collapses back into does not — a
            // keyboard over a page that is no longer searching is a keyboard with nothing to type
            // into.
            setFocus(shouldFocus)
        }
        .onAppear {
            // The docked bar swaps its collapsed label for a real field as it expands, so the field
            // the focus is meant for is new on this update — and the search view's field is new on
            // the one that presents it.
            setFocus(autofocus)
        }
    }

    private var leadingIcon: some View {
        Group {
            if showsBackButton {
                Button(action: onBack) {
                    Image(systemName: "arrow.left")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Back"))
            } else {
                Image(systemName: "magnifyingglass")
            }
        }
        .font(.system(size: ExpressiveSearchMetrics.iconSize * 0.8))
        .frame(width: ExpressiveSearchMetrics.iconSize, height: ExpressiveSearchMetrics.iconSize)
        .foregroundStyle(iconColor)
    }

    private var query: some View {
        Group {
            if isEditable {
                // The placeholder is drawn rather than passed as a `prompt`, which SwiftUI paints
                // with its own secondary colour: Material's is `onSurfaceVariant`, and on a
                // disabled field it is the same 38% as everything else in the row.
                TextField("", text: text)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    // The caret is the one part of a text field Material paints with the accent.
                    .tint(colors.primary)
                    .foregroundStyle(textColor)
                    .onSubmit { onSubmit(text.wrappedValue) }
                    .overlay(alignment: .leading) {
                        if text.wrappedValue.isEmpty {
                            Text(placeholder)
                                .lineLimit(1)
                                .foregroundStyle(placeholderColor)
                                .allowsHitTesting(false)
                        }
                    }
            } else {
                // A collapsed bar draws its query rather than editing it, and the whole row is the
                // tap target that opens the search view.
                collapsedQuery
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        // `bodyLarge`. Its 0.5 tracking is left to the system: SwiftUI's `tracking` reaches a
        // `Text` and not the text inside a `TextField`, and a placeholder tracked wider than the
        // query that replaces it would shift as you typed.
        .font(.system(size: ExpressiveSearchMetrics.textSize))
        .accessibilityLabel(Text(placeholder))
        .accessibilityAddTraits(.isSearchField)
    }

    @ViewBuilder
    private var collapsedQuery: some View {
        if text.wrappedValue.isEmpty {
            Text(placeholder).foregroundStyle(placeholderColor)
        } else {
            Text(verbatim: text.wrappedValue).foregroundStyle(textColor)
        }
    }

    private var clearButton: some View {
        Button {
            text.wrappedValue = ""
            // Clearing is not leaving: the field keeps the keyboard so the next query can be typed
            // straight away, which is what the trailing icon is for.
            if isEditable { focused = true }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: ExpressiveSearchMetrics.iconSize * 0.7))
                .frame(width: ExpressiveSearchMetrics.iconSize, height: ExpressiveSearchMetrics.iconSize)
                .foregroundStyle(iconColor)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Clear"))
    }

    /// Focus is taken on the *next* turn of the main queue rather than this one. The field that is
    /// to take it is created by the same update that asks for it — a collapsed bar draws its query
    /// as a label until it expands — and a `FocusState` written before SwiftUI has installed the
    /// field it belongs to is written to nothing.
    private func setFocus(_ shouldFocus: Bool) {
        guard shouldFocus else {
            focused = false
            return
        }
        DispatchQueue.main.async { focused = true }
    }

    /// Material's disabled content is `onSurface` at 38%, whichever part it is.
    private var iconColor: Color {
        isEnabled ? colors.onSurfaceVariant : colors.onSurface.opacity(0.38)
    }

    private var textColor: Color {
        isEnabled ? colors.onSurface : colors.onSurface.opacity(0.38)
    }

    private var placeholderColor: Color {
        isEnabled ? colors.onSurfaceVariant : colors.onSurface.opacity(0.38)
    }
}

/// A tap gesture only while the bar is collapsed. An editable field must keep its own taps, which
/// are how a caret is placed.
private struct TapToExpand: ViewModifier {
    let isActive: Bool
    let action: () -> Void

    func body(content: Content) -> some View {
        if isActive {
            content.onTapGesture(perform: action)
        } else {
            content
        }
    }
}

// MARK: - The full-screen search view

/// Presents the search view over the screen.
///
/// It is the platform's own presentation rather than a reimplementation of one — a cover on iOS, a
/// sheet on macOS, which has no cover. The arrival is the platform's, and nothing here adds to it:
/// an animation spent on this surface reaches the update that first gives it and its results a
/// size, and animating a layout from nothing is the contents flying in from a corner. What the
/// cover cannot be told on iOS 16 is how it should arrive, so the surface slides up from the bottom
/// rather than growing out of the bar.
private struct FullScreenSearchView<Trailing: View, Results: View>: ViewModifier {
    let isPresented: Binding<Bool>
    let text: Binding<String>
    let placeholder: LocalizedStringKey
    let onSubmit: (String) -> Void
    let trailing: Trailing
    let results: Results

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: isPresented) { view }
        #else
        content.sheet(isPresented: isPresented) {
            view.frame(minWidth: 360, minHeight: 480)
        }
        #endif
    }

    private var view: some View {
        ExpandedSearchSurface(
            text: text,
            placeholder: placeholder,
            onDismiss: { isPresented.wrappedValue = false },
            onSubmit: onSubmit,
            trailing: trailing,
            results: results
        )
    }
}

private struct ExpandedSearchSurface<Trailing: View, Results: View>: View {
    @Environment(\.expressiveColors) private var colors

    let text: Binding<String>
    let placeholder: LocalizedStringKey
    let onDismiss: () -> Void
    let onSubmit: (String) -> Void
    let trailing: Trailing
    let results: Results

    var body: some View {
        VStack(spacing: 0) {
            SearchInputField(
                text: text,
                placeholder: placeholder,
                isEditable: true,
                showsBackButton: true,
                autofocus: true,
                onTap: {},
                onBack: onDismiss,
                onSubmit: { query in
                    onDismiss()
                    onSubmit(query)
                },
                trailing: trailing
            )

            Rectangle()
                .fill(colors.outlineVariant)
                .frame(height: ExpressiveSearchMetrics.dividerHeight)

            ScrollView {
                results
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // Corner 0 and the full width: `SearchBarDefaults.fullScreenShape` is a rectangle, and the
        // container paints into the safe areas so the status bar sits on the search view rather than
        // on the page it covered.
        .background(colors.surfaceContainerHigh.ignoresSafeArea())
    }
}
