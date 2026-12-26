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

extension EnvironmentValues {
    /// The point a popup's content should scale out of. See ``ExpressivePopupPlacement``.
    var expressivePopupTransformOrigin: UnitPoint {
        get { self[ExpressivePopupTransformOriginKey.self] }
        set { self[ExpressivePopupTransformOriginKey.self] = newValue }
    }
}

extension View {
    /// Shows `popup` at its own size, over the window, where `placement` puts it. Compose's `Popup`
    /// with a `PopupPositionProvider`.
    ///
    /// A `.modal` popup is dismissed by a tap anywhere outside it, and that tap goes nowhere else.
    ///
    /// Arriving and leaving is the content's, as for ``expressivePresentation(isPresented:style:exitDuration:onDismissRequest:layer:)``,
    /// with the point to grow from in ``SwiftUI/EnvironmentValues/expressivePopupTransformOrigin``.
    func expressivePopup<Popup: View>(
        isPresented: Binding<Bool>,
        style: ExpressivePresentationStyle = .modal,
        exitDuration: TimeInterval,
        placement: @escaping (ExpressivePopupGeometry) -> ExpressivePopupPlacement,
        @ViewBuilder popup: () -> Popup
    ) -> some View {
        expressivePresentation(isPresented: isPresented, style: style, exitDuration: exitDuration) {
            ExpressivePopupLayer(
                dismissesOnOutsideTap: style == .modal,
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

            ZStack(alignment: .topLeading) {
                if dismissesOnOutsideTap {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: dismiss)
                        .accessibilityHidden(true)
                }

                popup
                    .environment(\.layoutDirection, layoutDirection)
                    .environment(\.expressivePopupTransformOrigin, placed.transformOrigin)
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
                    .offset(x: placed.origin.x, y: placed.origin.y)
                    // Until it has been measured there is nowhere right to put it.
                    .opacity(size == .zero ? 0 : 1)
            }
            // Placement is in window coordinates, which run left to right whatever the text does.
            .environment(\.layoutDirection, .leftToRight)
            .frame(width: window.width, height: window.height, alignment: .topLeading)
            .ignoresSafeArea()
        }
    }
}

private extension View {
    /// The popup's own size, but never larger than the window it has to fit in.
    func fixedSizeWithinWindow(_ window: CGSize) -> some View {
        frame(maxWidth: window.width, maxHeight: window.height, alignment: .topLeading)
            .fixedSize()
    }
}
