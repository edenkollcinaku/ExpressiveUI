import SwiftUI

/// Where a popup goes, and the point it should grow out of.
struct ExpressivePopupPlacement: Equatable {
    var origin: CGPoint
    /// In the popup's own unit space. A menu that opens downwards from its anchor grows from the
    /// top; one that had to open upwards grows from the bottom.
    var transformOrigin: UnitPoint = .center
}

/// What a popup has to place itself with. All in the window's coordinates.
struct ExpressivePopupGeometry {
    var anchor: CGRect
    var popup: CGSize
    /// The whole window.
    var window: CGSize
    /// The window less its safe areas.
    var safeArea: CGRect
    var layoutDirection: LayoutDirection
}

private struct ExpressivePopupTransformOriginKey: EnvironmentKey {
    static let defaultValue = UnitPoint.center
}

private struct ExpressivePopupMaxHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    /// The point a popup's content should scale out of, as `scaleEffect` takes it. See
    /// ``ExpressivePopupPlacement``.
    var expressivePopupTransformOrigin: UnitPoint {
        get { self[ExpressivePopupTransformOriginKey.self] }
        set { self[ExpressivePopupTransformOriginKey.self] = newValue }
    }

    /// The height a popup should scroll at rather than pass: the window less its bars, unless whoever
    /// shows it says otherwise. Nil outside a popup. A popup is shown at its ideal size, so it cannot
    /// find this out by asking.
    var expressivePopupMaxHeight: CGFloat? {
        get { self[ExpressivePopupMaxHeightKey.self] }
        set { self[ExpressivePopupMaxHeightKey.self] = newValue }
    }
}

extension View {
    /// Shows `popup` at its own size, over the window, where `placement` puts it. Compose's `Popup`
    /// with a `PopupPositionProvider`.
    ///
    /// A `.modal` popup is dismissed by a touch anywhere outside it, and that touch goes nowhere else.
    ///
    /// Arriving and leaving is the content's, as for ``expressivePresentation(isPresented:style:exitDuration:onDismissRequest:layer:)``,
    /// with the point to grow from in ``SwiftUI/EnvironmentValues/expressivePopupTransformOrigin``.
    ///
    /// `maxHeight` says what ``SwiftUI/EnvironmentValues/expressivePopupMaxHeight`` is, for a popup that
    /// is not to cover its anchor however long it is. Nil is the window less its bars.
    func expressivePopup<Popup: View>(
        isPresented: Binding<Bool>,
        style: ExpressivePresentationStyle = .modal,
        exitDuration: TimeInterval,
        onOutsidePress: (() -> Void)? = nil,
        maxHeight: ((ExpressivePopupGeometry) -> CGFloat)? = nil,
        placement: @escaping (ExpressivePopupGeometry) -> ExpressivePopupPlacement,
        @ViewBuilder popup: () -> Popup
    ) -> some View {
        expressivePresentation(
            isPresented: isPresented, style: style, exitDuration: exitDuration, onOutsidePress: onOutsidePress
        ) {
            ExpressivePopupLayer(
                dismissesOnOutsideTap: style == .modal,
                maxHeight: maxHeight,
                placement: placement,
                popup: popup()
            )
        }
    }
}

struct ExpressivePopupLayer<Popup: View>: View {
    @Environment(\.expressivePresentationAnchor) private var anchor
    @Environment(\.expressivePresentationDismiss) private var dismiss
    @Environment(\.layoutDirection) private var layoutDirection

    let dismissesOnOutsideTap: Bool
    var maxHeight: ((ExpressivePopupGeometry) -> CGFloat)?
    let placement: (ExpressivePopupGeometry) -> ExpressivePopupPlacement
    let popup: Popup

    @State private var size = CGSize.zero

    var body: some View {
        GeometryReader { safe in
            let insets = safe.safeAreaInsets
            let window = CGSize(
                width: safe.size.width + insets.leading + insets.trailing,
                height: safe.size.height + insets.top + insets.bottom
            )
            let left = layoutDirection == .rightToLeft ? insets.trailing : insets.leading
            let geometry = ExpressivePopupGeometry(
                anchor: anchor,
                popup: size,
                window: window,
                safeArea: CGRect(x: left, y: insets.top, width: safe.size.width, height: safe.size.height),
                layoutDirection: layoutDirection
            )
            let placed = placement(geometry)
            // Placement counts from the left, and `scaleEffect` from the leading edge.
            let transformOrigin = layoutDirection == .rightToLeft
                ? UnitPoint(x: 1 - placed.transformOrigin.x, y: placed.transformOrigin.y)
                : placed.transformOrigin

            ZStack(alignment: .topLeading) {
                if dismissesOnOutsideTap {
                    Color.clear
                        .contentShape(Rectangle())
                        // Android's popups go as soon as a finger comes down outside them, whatever
                        // it does next. A tap would wait for it to lift, and ignore one that moved.
                        .gesture(DragGesture(minimumDistance: 0).onChanged { _ in dismiss() })
                        .accessibilityHidden(true)
                }

                ExpressivePopupPosition(origin: placed.origin) {
                    popup
                        .environment(\.expressivePopupTransformOrigin, transformOrigin)
                        .environment(\.expressivePopupMaxHeight, maxHeight?(geometry) ?? safe.size.height)
                        .fixedSizeWithinWindow(window)
                        .background(
                            GeometryReader { proxy in
                                Color.clear
                                    .onAppear { size = proxy.size }
                                    .onChange(of: proxy.size) { size = $0 }
                                    .preference(
                                        key: ExpressivePopupFrameKey.self,
                                        value: proxy.frame(in: .global)
                                    )
                            }
                        )
                        // Until it has been measured there is nowhere right to put it.
                        .opacity(size == .zero ? 0 : 1)
                }
            }
            .frame(width: window.width, height: window.height, alignment: .topLeading)
            .ignoresSafeArea()
        }
    }
}

/// Fills the window and puts the popup at a point of it.
///
/// Placement is in window coordinates, which run left to right whatever the text does, and SwiftUI
/// mirrors a layout in a right-to-left one, so there the point is counted from the other side.
/// Laying the popup out left to right instead does not last: the direction the layer brought along
/// comes back when the layer is next updated, and the menu slides away.
private struct ExpressivePopupPosition: Layout {
    var origin: CGPoint

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let popup = subviews.first else { return }
        let width = popup.sizeThatFits(.unspecified).width
        let leading = subviews.layoutDirection == .rightToLeft ? bounds.width - origin.x - width : origin.x
        popup.place(
            at: CGPoint(x: bounds.minX + leading, y: bounds.minY + origin.y),
            proposal: .unspecified
        )
    }
}

private extension View {
    /// The popup's own size, but never larger than the window it has to fit in.
    func fixedSizeWithinWindow(_ window: CGSize) -> some View {
        frame(maxWidth: window.width, maxHeight: window.height, alignment: .topLeading)
            .fixedSize()
    }
}
