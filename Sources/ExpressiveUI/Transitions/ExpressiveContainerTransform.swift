import SwiftUI

public extension View {
    /// Grows this view into a page that fills the window, and back again. Material's container
    /// transform, for a card, a list item, a FAB or a search box that opens what it stands for.
    ///
    /// ```swift
    /// ArticleCard(article)
    ///     .expressiveContainerTransform(isPresented: $isOpen, containerColor: colors.surfaceContainerHighest) {
    ///         ArticlePage(article) { isOpen = false }
    ///     }
    /// ```
    ///
    /// One container changes its place, size, corners, colour and shadow. The page is laid out once,
    /// at the size it ends up with, and scaled to the container, so nothing in it moves about on the
    /// way. It can be turned round at any point, and it finds the view again if that has scrolled or
    /// changed size in the meantime.
    ///
    /// The Escape key and VoiceOver's two-finger scrub close the page by setting the binding, which
    /// is also how the page closes itself. It is over the window rather than in a navigation stack,
    /// so SwiftUI's own `dismiss` does not know about it.
    ///
    /// Inside the container this view is drawn a second time, so anything it keeps in its own
    /// `@State` starts afresh there. Keep what has to survive in the model.
    ///
    /// - Parameters:
    ///   - shape: This view's corners. Without it they are the theme's medium ones, a card's.
    ///   - containerColor: This view's colour, which fills the container below it as it grows.
    ///     `surface` by default.
    ///   - pageColor: What the page is on. `surface` by default. Its text and icons are `onSurface`
    ///     until it says otherwise.
    ///   - elevation: This view's shadow, which is gone by the time the page is there.
    ///   - page: What it opens into. It fills the window, with the safe areas as insets.
    func expressiveContainerTransform<Page: View>(
        isPresented: Binding<Bool>,
        shape: ExpressiveCornerShape? = nil,
        containerColor: Color? = nil,
        pageColor: Color? = nil,
        elevation: ExpressiveElevation = .level0,
        @ViewBuilder page: () -> Page
    ) -> some View {
        ExpressiveContainerTransform(
            isPresented: isPresented,
            container: ExpressiveTransformedContainer(
                shape: shape, color: containerColor, pageColor: pageColor, elevation: elevation
            ),
            source: self, page: page()
        )
    }

    /// Grows a view whose four corners are the same into a page that fills the window.
    /// See ``SwiftUI/View/expressiveContainerTransform(isPresented:shape:containerColor:pageColor:elevation:page:)``.
    func expressiveContainerTransform<Page: View>(
        isPresented: Binding<Bool>,
        cornerRadius: ExpressiveCorner,
        containerColor: Color? = nil,
        pageColor: Color? = nil,
        elevation: ExpressiveElevation = .level0,
        @ViewBuilder page: () -> Page
    ) -> some View {
        expressiveContainerTransform(
            isPresented: isPresented, shape: ExpressiveCornerShape(cornerRadius),
            containerColor: containerColor, pageColor: pageColor, elevation: elevation, page: page
        )
    }
}

/// What the container looks like while it is still a card.
struct ExpressiveTransformedContainer {
    /// Nil for the theme's medium corners.
    var shape: ExpressiveCornerShape?
    var color: Color?
    var pageColor: Color?
    var elevation = ExpressiveElevation.level0
}

/// `MaterialContainerTransform`'s durations: `motionDurationLong2` there and `motionDurationMedium4`
/// back, both on the emphasized curve.
enum ExpressiveContainerTransformMotion {
    static let enter = Animation.expressiveEmphasized
    static let exitDuration = ExpressiveDuration.medium4
    static let exit = ExpressiveEmphasizedCurve.animation(duration: exitDuration)
    /// The layer is kept a little longer than it takes to get back, because what lets the card be
    /// seen again is the container arriving and not a clock.
    static let removal = exitDuration + 0.1
}

private struct ExpressiveContainerTransform<Source: View, Page: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var isPresented: Bool
    let container: ExpressiveTransformedContainer
    let source: Source
    let page: Page

    /// Whether the container has taken this view's place.
    @State private var isOut = false
    @AccessibilityFocusState private var hasFocus: Bool

    var body: some View {
        source
            // A cross-fade leaves it where it is.
            .opacity(isOut && !reduceMotion ? 0 : 1)
            .accessibilityFocused($hasFocus)
            .expressivePresentation(
                isPresented: $isPresented,
                // On its way home the container is only a picture, and the screen under it can be used.
                style: isPresented ? .modal : .passthrough(isInteractive: false),
                exitDuration: ExpressiveContainerTransformMotion.removal
            ) {
                ExpressiveContainerTransformLayer(container: container, source: source, page: page, onChange: change)
            }
            // The container says when it is home. One that was sent back before it had left has nothing
            // to say, nor has one whose time ran out while the app was too busy to draw it.
            .task(id: isPresented) {
                guard !isPresented else { return }
                try? await Task.sleep(nanoseconds: UInt64(ExpressiveContainerTransformMotion.removal * 1e9))
                if !Task.isCancelled, isOut { change(isOut: false) }
            }
    }

    private func change(isOut: Bool) {
        self.isOut = isOut
        // Back to what the reader opened, rather than to the top of the page.
        if !isOut { hasFocus = true }
    }
}

private struct ExpressiveContainerTransformLayer<Source: View, Page: View>: View {
    @Environment(\.expressivePresentationIsVisible) private var isVisible
    @Environment(\.expressivePresentationAnchor) private var anchor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let container: ExpressiveTransformedContainer
    let source: Source
    let page: Page
    /// Told when the container takes the source's place, and when it gives it back.
    let onChange: (Bool) -> Void

    @State private var isHome = false

    var body: some View {
        ExpressiveContainerTransformStage(
            openness: isVisible ? 1 : 0, reducesMotion: reduceMotion,
            anchor: anchor, container: container, source: source, page: page,
            onLeave: { change(isHome: false) },
            onArrive: ExpressiveScreenReader.screenChanged,
            onReturn: { change(isHome: true) }
        )
        .animation(
            isVisible ? ExpressiveContainerTransformMotion.enter : ExpressiveContainerTransformMotion.exit,
            value: isVisible
        )
        .expressiveAccessibilityHidden(!isVisible)
        .opacity(isHome ? 0 : 1)
        .onAppear { change(isHome: false) }
    }

    /// In one go, so that the card is there again in the same frame the container goes in.
    private func change(isHome: Bool) {
        self.isHome = isHome
        onChange(!isHome)
    }
}

/// The container at one point of its journey, over the whole window.
struct ExpressiveContainerTransformStage<Source: View, Page: View>: View, Animatable {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var course = ExpressiveContainerCourse()

    /// 0 for the card and 1 for the page.
    var openness: Double
    /// Which journey a still is of. Nil is for one that moves, which finds out for itself.
    var fixedCourse: ExpressiveContainerTransformGeometry.Course?
    var reducesMotion = false
    /// The card, in the window's coordinates.
    let anchor: CGRect
    let container: ExpressiveTransformedContainer
    let source: Source
    let page: Page
    var onLeave: () -> Void = {}
    var onArrive: () -> Void = {}
    var onReturn: () -> Void = {}

    /// `MaterialContainerTransform.scrimColor`.
    static var scrimOpacity: Double { 0.32 }

    var animatableData: Double {
        get { openness }
        set { openness = newValue }
    }

    var body: some View {
        GeometryReader { safe in
            if reducesMotion {
                wholePage(in: safe).opacity(min(max(openness, 0), 1))
            } else {
                transform(in: safe)
            }
        }
        .onChange(of: openness > ExpressiveContainerCourse.slack) { hasLeft in
            hasLeft ? onLeave() : onReturn()
        }
        .onChange(of: openness >= 1 - ExpressiveContainerCourse.slack) { hasArrived in
            if hasArrived { onArrive() }
        }
    }

    private func transform(in safe: GeometryProxy) -> some View {
        let insets = safe.safeAreaInsets
        let left = layoutDirection == .rightToLeft ? insets.trailing : insets.leading
        let window = CGRect(
            x: 0, y: 0,
            width: safe.size.width + insets.leading + insets.trailing,
            height: safe.size.height + insets.top + insets.bottom
        )
        let geometry = ExpressiveContainerTransformGeometry(source: anchor, page: window)
        let frame = geometry.frame(openness: openness, course: fixedCourse ?? course.course(at: openness))
        let shape = ExpressiveContainerShape(
            // This is laid out inside the safe area, and the container is not.
            rect: frame.container.offsetBy(dx: -left, dy: -insets.top),
            corners: geometry.corners(
                container.shape ?? ExpressiveCornerShape(corners.medium), at: frame,
                isMirrored: layoutDirection == .rightToLeft
            )
        )

        return ZStack(alignment: .topLeading) {
            colors.scrim.opacity(Self.scrimOpacity * min(max(openness, 0), 1))
                .ignoresSafeArea()

            shape.fill(container.color ?? colors.surface)
                .expressiveElevation(from: container.elevation, to: .level0, progress: openness)

            ZStack(alignment: .topLeading) {
                source
                    .environment(\.layoutDirection, layoutDirection)
                    .frame(width: anchor.width, height: anchor.height)
                    .modifier(
                        ExpressivePlacement(
                            scale: frame.sourceScale, anchor: .topLeading,
                            offset: CGSize(
                                width: frame.sourceOrigin.x - left, height: frame.sourceOrigin.y - insets.top
                            )
                        )
                        .ignoredByLayout()
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                wholePage(in: safe)
                    .environment(\.layoutDirection, layoutDirection)
                    .opacity(frame.pageOpacity)
                    .modifier(
                        ExpressivePlacement(
                            scale: frame.pageScale,
                            // The window's corner, which is outside the page by the safe area.
                            anchor: UnitPoint(
                                x: -left / max(safe.size.width, 1), y: -insets.top / max(safe.size.height, 1)
                            ),
                            offset: CGSize(width: frame.pageOrigin.x, height: frame.pageOrigin.y)
                        )
                        .ignoredByLayout()
                    )
            }
            .frame(width: safe.size.width, height: safe.size.height, alignment: .topLeading)
            .clipShape(ExpressiveContainerClip(shape: shape, isOpen: openness >= 1 - ExpressiveContainerCourse.slack))
        }
        // The anchor is in window coordinates, which run left to right whatever the text does.
        .environment(\.layoutDirection, .leftToRight)
    }

    /// At its final size from the start, and one picture to fade.
    private func wholePage(in safe: GeometryProxy) -> some View {
        page
            // It is on a surface of its own, and not on whatever the view it came from is on.
            .expressiveContentColor(colors.onSurface)
            .frame(width: safe.size.width, height: safe.size.height)
            .background { (container.pageColor ?? colors.surface).ignoresSafeArea() }
            .compositingGroup()
    }
}

private struct ExpressiveContainerShape: Shape {
    let rect: CGRect
    let corners: ExpressiveCornerShape

    func path(in bounds: CGRect) -> Path { corners.path(in: rect) }
}

/// Once open there is nothing to cut the page off at, and the window may be changing size.
private struct ExpressiveContainerClip: Shape {
    let shape: ExpressiveContainerShape
    let isOpen: Bool

    func path(in bounds: CGRect) -> Path {
        isOpen
            ? Path(bounds.insetBy(dx: -CGFloat.expressiveUnbounded, dy: -CGFloat.expressiveUnbounded))
            : shape.path(in: bounds)
    }
}

/// What to tell a screen reader when the page under it is another one.
enum ExpressiveScreenReader {
    @MainActor static func screenChanged() {
        #if canImport(UIKit)
        UIAccessibility.post(notification: .screenChanged, argument: nil)
        #endif
    }
}
