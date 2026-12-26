import SwiftUI

/// What the view a bar opens is told, apart from what is in it.
struct ExpressiveSearchViewOptions {
    var presentation = ExpressiveSearchPresentation.fullScreen
    var tableHeight: CGFloat?
    var dockedShape: ExpressiveCornerShape?
    var dropdownShape = ExpressiveCornerShape(.points(ExpressiveSearchMetrics.dropdownCorner))
    var dropdownGap = ExpressiveSearchMetrics.dropdownGap
    var elevation = ExpressiveElevation.level0
    var collapsesOnSubmit = true
    var progress: Binding<Double>?
}

extension ExpressiveSearchPresentation {
    /// `rememberSearchBarState`, `rememberContainedSearchBarState` and `rememberSearchBarWithGapState`.
    func opening(in motion: ExpressiveMotionScheme) -> ExpressiveSpring {
        switch self {
        case .fullScreen, .docked: return motion.slowSpatialSpring
        case .fullScreenContained: return motion.fastSpatialSpring
        case .dockedWithGap: return motion.defaultSpatialSpring
        }
    }

    func closing(in motion: ExpressiveMotionScheme) -> ExpressiveSpring {
        switch self {
        case .fullScreen, .docked: return motion.defaultSpatialSpring
        case .fullScreenContained, .dockedWithGap: return motion.fastSpatialSpring
        }
    }
}

/// The open view: a field and results over the window, on their way from the bar or back to it.
struct ExpressiveSearchView<Field: View, Results: View>: View {
    @Environment(\.expressivePresentationIsVisible) private var isVisible
    @Environment(\.expressivePresentationIsImmediate) private var isImmediate
    @Environment(\.expressivePresentationAnchor) private var anchor
    @Environment(\.expressiveMotion) private var motion

    let view: ExpressiveSearchViewOptions
    let options: ExpressiveSearchFieldOptions
    /// Whether it is there without having come: a bar that was made open.
    let startsOpen: Bool
    @Binding var isOpen: Bool
    let close: () -> Void
    @ViewBuilder let field: (_ isLeaving: Bool) -> Field
    @ViewBuilder let results: Results

    /// `animatable` and `contentAnimatable`.
    @State private var progress: CGFloat = 0
    @State private var contentOpacity: Double = 0
    /// Whether it has been told to come yet. Before that it is not on its way out.
    @State private var hasArrived = false

    var body: some View {
        GeometryReader { safe in
            let insets = safe.safeAreaInsets
            let window = CGSize(
                width: safe.size.width + insets.leading + insets.trailing,
                height: safe.size.height + insets.top + insets.bottom
            )
            ExpressiveSearchFrame(
                progress: progress,
                contentOpacity: contentOpacity,
                view: view,
                options: options,
                collapsed: anchor,
                window: window,
                insets: insets,
                isLeaving: hasArrived && !isVisible,
                close: close,
                onOpen: { isOpen = $0 },
                field: field(hasArrived && !isVisible),
                results: results
            )
            .frame(width: window.width, height: window.height, alignment: .topLeading)
            .ignoresSafeArea()
        }
        // The results of one search are not in an app bar of another.
        .environment(\.expressiveSearchAppBar, nil)
        .onChange(of: isVisible) { move(isOpening: $0) }
        .onAppear { if isVisible { move(isOpening: true) } }
        .onDisappear {
            isOpen = false
            view.progress?.wrappedValue = 0
        }
    }

    /// `animateToExpanded` and `animateToCollapsed`.
    private func move(isOpening: Bool) {
        let end: CGFloat = isOpening ? 1 : 0
        hasArrived = true
        // `snapTo`.
        guard !isImmediate, !(isOpening && startsOpen) else {
            progress = end
            contentOpacity = end
            return
        }
        let spring = isOpening ? view.presentation.opening(in: motion) : view.presentation.closing(in: motion)
        withAnimation(spring.animation) { progress = end }
        // `AnimationForContentFadeInSpec` and `AnimationForContentFadeOutSpec`.
        withAnimation(
            isOpening
                ? ExpressiveEasing.standardAccelerate.animation(duration: ExpressiveDuration.short2)
                    .delay(ExpressiveDuration.short1)
                : ExpressiveEasing.standardDecelerate.animation(duration: ExpressiveDuration.short2)
        ) { contentOpacity = end }
    }
}

/// The view at one point of its way. `Animatable`, so that the parts are laid out anew on every frame
/// as Compose does it, and not each slid between two finished layouts.
private struct ExpressiveSearchFrame<Field: View, Results: View>: View, Animatable {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.layoutDirection) private var layoutDirection

    var progress: CGFloat
    /// Not a part of `animatableData`: what changes that last says how all of it moves.
    let contentOpacity: Double
    let view: ExpressiveSearchViewOptions
    let options: ExpressiveSearchFieldOptions
    let collapsed: CGRect
    let window: CGSize
    let insets: EdgeInsets
    let isLeaving: Bool
    let close: () -> Void
    let onOpen: (Bool) -> Void
    let field: Field
    let results: Results

    /// How tall the results are with nothing to hold them back.
    @State private var resultsHeight: CGFloat = 0
    /// Where the results of a dropdown are on their way down from behind the bar, and what a whole
    /// way is: half of what could be seen of them when they set out.
    @State private var slide: CGFloat = 0
    @State private var slideDistance: CGFloat = 0
    /// Whether there has been a dropdown. A view that is closed before that closes without one.
    @State private var hasDropped = false

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    /// Below 0 the view would be on its way open again.
    private var position: CGFloat { isLeaving ? max(progress, 0) : progress }
    private var fraction: Double { min(max(progress, 0), 1) }
    /// `currentValue`. Compose takes the view away here, so the last of the spring is not seen.
    private var isOpen: Bool { progress > ExpressiveSearchMetrics.arrivalTolerance }

    var body: some View {
        ZStack(alignment: .topLeading) {
            switch view.presentation {
            case .fullScreen, .fullScreenContained: fullScreen
            case .docked: docked
            case .dockedWithGap: dropdown
            }
        }
        .frame(width: window.width, height: window.height, alignment: .topLeading)
        .opacity(isLeaving && !isOpen ? 0 : 1)
        .onChange(of: isOpen, perform: onOpen)
        .onChange(of: fraction) { view.progress?.wrappedValue = $0 }
    }

    /// Puts a part where the arithmetic says it is.
    private func place<Part: View>(_ part: Part, in frame: CGRect) -> some View {
        part
            .frame(width: max(frame.width, 0), height: max(frame.height, 0), alignment: .top)
            // The window's coordinates run left to right, and an offset from the leading edge.
            .offset(x: isRightToLeft ? window.width - frame.maxX : frame.minX, y: frame.minY)
    }

    private var isRightToLeft: Bool { layoutDirection == .rightToLeft }

    // MARK: Full screen

    @ViewBuilder
    private var fullScreen: some View {
        let isContained = view.presentation == .fullScreenContained
        let geometry = ExpressiveFullScreenSearchGeometry(
            collapsed: collapsed,
            window: window,
            insets: EdgeInsets(
                top: insets.top,
                leading: isRightToLeft ? insets.trailing : insets.leading,
                bottom: insets.bottom,
                trailing: isRightToLeft ? insets.leading : insets.trailing
            ),
            isContained: isContained,
            progress: position
        )

        let shape = geometry.shape(from: options.shape)

        place(
            shape
                .fill(
                    isContained
                        ? options.colors.containedBackground ?? scheme.surfaceContainerLow
                        : options.colors.resolvedContainer(in: scheme)
                )
                .expressiveElevation(view.elevation)
                .opacity(isContained ? fraction : 1),
            in: geometry.surface
        )
        .accessibilityHidden(true)

        place(field, in: geometry.field)

        place(
            VStack(spacing: 0) {
                if !isContained { divider }
                scrollingResults(clearing: insets.bottom)
            }
            .opacity(isContained ? contentOpacity : fraction)
            .frame(width: geometry.content.width, height: geometry.content.height, alignment: .top)
            // A `Surface` clips what is on it. The results make room for the keyboard at their end, which
            // may be more than the surface has so far.
            .offset(
                x: isRightToLeft
                    ? geometry.surface.maxX - geometry.content.maxX : geometry.content.minX - geometry.surface.minX,
                y: geometry.content.minY - geometry.surface.minY
            )
            .frame(width: geometry.surface.width, height: geometry.surface.height, alignment: .topLeading)
            .clipShape(shape),
            in: geometry.surface
        )
    }

    // MARK: Docked

    private var dockedGeometry: ExpressiveDockedSearchGeometry {
        let isDropdown = view.presentation == .dockedWithGap
        let line: CGFloat = isDropdown ? 0 : 1
        return ExpressiveDockedSearchGeometry(
            collapsed: collapsed,
            windowHeight: window.height,
            bottom: window.height - insets.bottom,
            contentHeight: line + (view.tableHeight ?? resultsHeight),
            gap: isDropdown ? view.dropdownGap : nil,
            hasMinHeight: view.tableHeight == nil,
            progress: position
        )
    }

    @ViewBuilder
    private var docked: some View {
        // `SearchViewTokens.DockedContainerShape`.
        let shape = view.dockedShape ?? ExpressiveCornerShape(corners.extraLarge)
        let height = dockedGeometry.height

        outside

        place(
            VStack(spacing: 0) {
                field.frame(height: collapsed.height)
                divider
                scrollingResults(clearing: 0)
            }
            .frame(height: height, alignment: .top)
            .background {
                shape
                    .fill(options.colors.resolvedContainer(in: scheme))
                    .expressiveElevation(view.elevation)
            }
            .clipShape(shape),
            in: CGRect(x: collapsed.minX, y: collapsed.minY, width: collapsed.width, height: height)
        )
    }

    @ViewBuilder
    private var dropdown: some View {
        let height = dockedGeometry.dropdownHeight
        let container = options.colors.resolvedContainer(in: scheme)
        // `hasSufficientProgress && targetValue == Expanded`.
        let hasResults = progress > ExpressiveSearchMetrics.dropdownThreshold && !isLeaving

        scrim

        place(
            field.background { options.shape.fill(container).expressiveElevation(view.elevation) },
            in: collapsed
        )

        place(
            // The surface is there from the start. Only what is on it comes in and moves.
            scrollingResults(clearing: 0)
                .modifier(ExpressiveSearchSlide(progress: slide, distance: slideDistance))
                .opacity(contentOpacity)
                .frame(height: height, alignment: .top)
                .background { view.dropdownShape.fill(container).expressiveElevation(view.elevation) }
                .clipShape(view.dropdownShape),
            in: CGRect(
                x: collapsed.minX, y: collapsed.maxY + view.dropdownGap, width: collapsed.width, height: height
            )
        )
        .opacity(hasResults || (isLeaving && hasDropped) ? 1 : 0)
        .onChange(of: hasResults) { hasResults in
            if hasResults { hasDropped = true }
            slideDistance = height / 2
            let spring = hasResults ? view.presentation.opening(in: motion) : view.presentation.closing(in: motion)
            withAnimation(spring.animation) { slide = hasResults ? 1 : 0 }
        }
    }

    // MARK: Around it

    /// A finger that comes down outside a focusable `Popup` closes it, whatever it does next.
    private var outside: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in close() })
            .accessibilityHidden(true)
    }

    /// The scrim is a thing of its own on Android, and is clicked like one: when the finger is lifted.
    @ViewBuilder
    private var scrim: some View {
        let color = options.colors.resolvedScrim(in: scheme)
        if color == .clear {
            outside
        } else {
            color
                .opacity(fraction)
                .contentShape(Rectangle())
                .onTapGesture(perform: close)
                .accessibilityHidden(true)
        }
    }

    // MARK: The results

    /// `SearchViewTokens.DividerColor`.
    private var divider: some View { ExpressiveDivider(color: options.colors.divider ?? scheme.outline) }

    /// - Parameter clearing: The part of the window's bottom they can be scrolled clear of. The home
    ///   indicator and the keyboard lie over them until then.
    private func scrollingResults(clearing inset: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { results }
                .frame(maxWidth: .infinity, alignment: .leading)
                .expressiveFont(\.bodyLarge)
                .expressiveContentColor(scheme.onSurface)
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { resultsHeight = proxy.size.height }
                            .onChange(of: proxy.size.height) { resultsHeight = $0 }
                    }
                )
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: inset) }
    }
}

/// The way down of the results, which a new `distance` is no part of.
private struct ExpressiveSearchSlide: ViewModifier, Animatable {
    var progress: CGFloat
    let distance: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.offset(y: -distance * (1 - progress))
    }
}
