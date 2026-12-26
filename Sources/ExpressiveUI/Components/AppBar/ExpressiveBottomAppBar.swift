import SwiftUI

// Ported from `BottomAppBar` in AppBar.kt of `androidx.compose.material3`.

enum ExpressiveBottomAppBarMetrics {
    /// `BottomAppBarTokens.ContainerHeight`.
    static let height: CGFloat = 80
    /// `BottomAppBarDefaults.ContentPadding`: 16 less the 12 that an icon button has around its icon.
    static let contentPadding = EdgeInsets(top: 4, leading: 4, bottom: 0, trailing: 4)
    /// `FABVerticalPadding` and `FABHorizontalPadding`: 12 above the button and 16 after it, with the
    /// content padding in that.
    static let buttonPadding = EdgeInsets(top: 8, leading: 0, bottom: 0, trailing: 12)
}

/// Material 3's bottom app bar: a few actions at the bottom of a screen, and a floating action button for
/// the one that matters most.
///
/// ```swift
/// ExpressiveBottomAppBar {
///     Button("Archive", systemImage: "archivebox") { archive() }
///     Button("Edit", systemImage: "pencil") { edit() }
/// } floatingActionButton: {
///     Button("Add", systemImage: "plus") { add() }
/// }
/// ```
///
/// The actions are standard icon buttons that stay round, unless they have a style of their own. The
/// floating action button is painted `secondaryContainer` and casts no shadow, being on the bar:
/// `bottomAppBarFabColor` and `bottomAppBarFabElevation()`.
///
/// Put it in an ``ExpressiveScaffold``, or in a `safeAreaInset(edge: .bottom)`. The bar is 80 high and
/// paints on into the safe area below it, so the home indicator lies on it.
///
/// This is the baseline bar. The Expressive update has a lower one in its place, without a floating action
/// button, which Compose calls `FlexibleBottomAppBar` and which is ``ExpressiveDockedToolbar`` here.
public struct ExpressiveBottomAppBar<Content: View>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.expressiveTonalElevation) private var tonalElevation

    private let containerColor: Color?
    private let contentColor: Color?
    private let contentPadding: EdgeInsets
    private let scrollBehavior: ExpressiveToolbarScrollBehavior?
    private let content: Content

    /// A bar with a content of its own, which is laid out in a row from the start.
    ///
    /// - Parameters:
    ///   - containerColor: Nil is `surfaceContainer`.
    ///   - contentColor: Nil is what is legible on the container.
    ///   - contentPadding: Nil is 4 at the top and at both ends.
    ///   - scrollBehavior: Takes the bar off the screen as the content scrolls. The scroll view needs it
    ///     too, in `expressiveScrollBehavior`.
    public init(
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        contentPadding: EdgeInsets? = nil,
        scrollBehavior: ExpressiveToolbarScrollBehavior? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.contentPadding = contentPadding ?? ExpressiveBottomAppBarMetrics.contentPadding
        self.scrollBehavior = scrollBehavior
        self.content = content()
    }

    /// Actions from the start of the bar, and a floating action button at its end.
    public init<Actions: View, FloatingActionButton: View>(
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        contentPadding: EdgeInsets? = nil,
        scrollBehavior: ExpressiveToolbarScrollBehavior? = nil,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder floatingActionButton: () -> FloatingActionButton
    ) where Content == ExpressiveBottomAppBarContent<Actions, FloatingActionButton> {
        self.init(
            containerColor: containerColor, contentColor: contentColor, contentPadding: contentPadding,
            scrollBehavior: scrollBehavior
        ) {
            ExpressiveBottomAppBarContent(actions: actions(), floatingActionButton: floatingActionButton())
        }
    }

    public var body: some View {
        if let scrollBehavior {
            ExpressiveDockedToolbarExit(
                behavior: scrollBehavior, height: ExpressiveBottomAppBarMetrics.height
            ) { bar(height: $0) }
        } else {
            bar(height: ExpressiveBottomAppBarMetrics.height)
        }
    }

    private func bar(height: CGFloat) -> some View {
        let container = containerColor ?? colors.surfaceContainer
        return HStack(spacing: 0) { content }
            .buttonStyle(ExpressiveIconButtonStyle.inBar)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(contentPadding)
            .frame(height: ExpressiveBottomAppBarMetrics.height)
            .frame(height: height, alignment: .top)
            .expressiveContentColor(contentColor ?? colors.contentColor(for: container) ?? surrounding)
            .background {
                // `BottomAppBarDefaults.ContainerElevation` is 0: no shadow.
                colors.tinted(container, at: tonalElevation)
                    .ignoresSafeArea(edges: [.horizontal, .bottom])
                    // A `Surface` keeps the touches that land on it from the page behind it.
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .contain)
    }
}

/// What a bottom app bar with a floating action button holds.
public struct ExpressiveBottomAppBarContent<Actions: View, FloatingActionButton: View>: View {
    let actions: Actions
    let floatingActionButton: FloatingActionButton

    public var body: some View {
        HStack(spacing: 0) { actions }
            .frame(maxWidth: .infinity, alignment: .leading)
        floatingActionButton
            .buttonStyle(.expressiveFAB(color: .secondaryContainer, elevation: .flatFAB))
            .padding(ExpressiveBottomAppBarMetrics.buttonPadding)
            .frame(maxHeight: .infinity, alignment: .top)
    }
}
