import SwiftUI

public extension View {
    /// Opens an ``ExpressiveMenu`` from this view. Compose's `DropdownMenuPopup`.
    ///
    /// ```swift
    /// Button("Options") { showingMenu = true }
    ///     .buttonStyle(.expressive(.tonal))
    ///     .expressiveMenu(isPresented: $showingMenu, groups: groups)
    /// ```
    ///
    /// The menu goes over everything in the window. A touch anywhere outside closes it and does
    /// nothing else, and so do the Escape key and VoiceOver's two-finger scrub. It scrolls if it is
    /// taller than the window.
    ///
    /// - Parameters:
    ///   - anchorPosition: Which side of this view to open on. Another is used if there is no room.
    ///   - offset: How far to move the menu from there. Its width counts from the leading edge.
    ///   - elevation: How far each group floats. `MenuTokens.ContainerElevation`, level 2.
    ///   - colors: `.standard`, `.vibrant`, or either with some of its colours changed.
    ///   - width: Nil is as wide as the widest item, within limits.
    func expressiveMenu(
        isPresented: Binding<Bool>,
        anchorPosition: ExpressiveMenuAnchorPosition = .below,
        offset: CGSize = .zero,
        elevation: ExpressiveElevation = .level2,
        colors: ExpressiveMenuColors = .standard,
        width: CGFloat? = nil,
        groups: [ExpressiveMenuGroup]
    ) -> some View {
        expressiveMenuPopup(isPresented: isPresented, anchorPosition: anchorPosition, offset: offset) {
            ExpressiveMenu(groups: groups, elevation: elevation, colors: colors, width: width)
        }
    }

    /// Opens views of your own from this one, stacked and placed as a menu is: an ``ExpressiveMenu``
    /// with something under it, say. Compose's `DropdownMenuPopup` with other content.
    ///
    /// Every view is made as wide as the widest, and nothing goes between them.
    func expressiveMenu<Content: View>(
        isPresented: Binding<Bool>,
        anchorPosition: ExpressiveMenuAnchorPosition = .below,
        offset: CGSize = .zero,
        @ViewBuilder content: () -> Content
    ) -> some View {
        expressiveMenuPopup(isPresented: isPresented, anchorPosition: anchorPosition, offset: offset) {
            ExpressiveMenuScroll(shadowRoom: 8) {
                ExpressiveMenuColumn { content() }
            }
        }
    }

    /// Opens an ``ExpressiveDropdownMenu`` from this view. Compose's `DropdownMenu`.
    ///
    /// ```swift
    /// ExpressiveIconButton(systemImage: "ellipsis") { showingMenu = true }
    ///     .expressiveDropdownMenu(isPresented: $showingMenu, items: items)
    /// ```
    ///
    /// - Parameters:
    ///   - offset: How far to move the menu from under this view's leading edge.
    ///   - initialItem: The item to have in view when the menu opens, if there are too many to show
    ///     at once.
    func expressiveDropdownMenu(
        isPresented: Binding<Bool>,
        offset: CGSize = .zero,
        elevation: ExpressiveElevation = .level2,
        colors: ExpressiveMenuColors = .standard,
        shape: ExpressiveCornerShape? = nil,
        borderColor: Color? = nil,
        borderWidth: CGFloat = 1,
        width: CGFloat? = nil,
        initialItem: Int? = nil,
        items: [ExpressiveMenuItem]
    ) -> some View {
        // `DropdownMenu` passes a `horizontalMargin` of 0.
        expressiveMenuPopup(isPresented: isPresented, offset: offset, horizontalMargin: 0) {
            ExpressiveDropdownMenu(
                items: items, elevation: elevation, colors: colors, shape: shape,
                borderColor: borderColor, borderWidth: borderWidth, width: width, initialItem: initialItem
            )
        }
    }

    /// Opens an ``ExpressiveMenu`` from the given edge of this view.
    @available(*, deprecated, message: "Use anchorPosition: .below, .above, .leading or .trailing")
    func expressiveMenu(
        isPresented: Binding<Bool>,
        arrowEdge: Edge,
        elevation: ExpressiveElevation = .level2,
        groups: [ExpressiveMenuGroup]
    ) -> some View {
        expressiveMenu(
            isPresented: isPresented,
            anchorPosition: ExpressiveMenuAnchorPosition(popoverArrowEdge: arrowEdge),
            elevation: elevation, groups: groups
        )
    }
}

extension ExpressiveMenuAnchorPosition {
    /// The menu used to be a popover, which takes the edge of the view its arrow is on. On an iPhone
    /// `.top` meant under the view all the same, and it was the default, so it still does.
    init(popoverArrowEdge edge: Edge) {
        switch edge {
        case .top: self = .below
        case .bottom: self = .above
        case .leading: self = .leading
        case .trailing: self = .trailing
        }
    }
}

extension View {
    /// The popup every menu opens in: placed against this view, grown out of it, and as tall as the
    /// window allows.
    func expressiveMenuPopup<Menu: View>(
        isPresented: Binding<Bool>,
        style: ExpressivePresentationStyle = .modal,
        anchorPosition: ExpressiveMenuAnchorPosition = .below,
        offset: CGSize = .zero,
        horizontalMargin: CGFloat = ExpressiveMenuAnchorPosition.horizontalMargin,
        @ViewBuilder menu: () -> Menu
    ) -> some View {
        expressiveMenuPopup(
            isPresented: isPresented,
            style: style,
            // A submenu's items close the menu it belongs to, not only the submenu.
            dismiss: style == .modal ? { isPresented.wrappedValue = false } : nil,
            placement: { anchorPosition.placement(in: $0, offset: offset, horizontalMargin: horizontalMargin) },
            menu: menu
        )
    }

    /// The same, with a place and a height of the caller's own working out.
    ///
    /// `dismiss` is what an item that closes its menu does. Nil leaves it to the menu this one is in.
    func expressiveMenuPopup<Menu: View>(
        isPresented: Binding<Bool>,
        style: ExpressivePresentationStyle,
        dismiss: (() -> Void)?,
        onOutsidePress: (() -> Void)? = nil,
        maxHeight: ((ExpressivePopupGeometry) -> CGFloat)? = nil,
        placement: @escaping (ExpressivePopupGeometry) -> ExpressivePopupPlacement,
        @ViewBuilder menu: () -> Menu
    ) -> some View {
        expressivePopup(
            isPresented: isPresented,
            style: style,
            // Compose keeps the popup until both springs have finished. The fade is over by now, and
            // there is nothing to see of the rest.
            exitDuration: 0.2,
            onOutsidePress: onOutsidePress,
            maxHeight: maxHeight,
            placement: placement
        ) {
            ExpressiveMenuPopup(dismiss: dismiss, menu: menu())
        }
    }
}

/// How a menu comes and goes. `DropdownMenuPopupContent`: the size on one spring and the fade on
/// another, out of the point nearest the view it was opened from.
private struct ExpressiveMenuPopup<Menu: View>: View {
    @Environment(\.expressivePresentationIsVisible) private var isVisible
    @Environment(\.expressivePopupTransformOrigin) private var origin
    @Environment(\.expressivePopupMaxHeight) private var maxHeight
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveMenuDismiss) private var parentDismiss

    /// `ClosedScaleTarget`.
    private let closedScale: CGFloat = 0.8

    let dismiss: (() -> Void)?
    let menu: Menu

    var body: some View {
        menu
            .environment(\.expressiveMenuDismiss, dismiss ?? parentDismiss)
            .environment(\.expressiveMenuMaxHeight, maxHeight)
            // On its way out a menu has had its answer.
            .allowsHitTesting(isVisible)
            .scaleEffect(isVisible ? 1 : closedScale, anchor: origin)
            .animation(motion.fastSpatial, value: isVisible)
            // Fades as one picture, as a `graphicsLayer` does. Otherwise the shadow, which is black all
            // the way across, shows through the half-faded card and the menu darkens before it lightens.
            .compositingGroup()
            .opacity(isVisible ? 1 : 0)
            .animation(motion.fastEffects, value: isVisible)
    }
}
