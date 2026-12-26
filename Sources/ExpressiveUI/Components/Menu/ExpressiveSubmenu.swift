import SwiftUI

/// Which of a menu's submenus is open. There is one at most.
///
/// A press opens one and leaves it open. A pointer opens one by resting on its item, and it stays
/// for as long as the pointer is on the item or in the submenu. Material's sample has the two as
/// `expanded = itemChecked || itemHovered`, on every item for itself, so there a pointer can open a
/// second submenu over the first.
struct ExpressiveSubmenus: Equatable {
    /// An item's place in its menu.
    struct ID: Hashable {
        /// Which menu, where a popup has several in it.
        var menu: Namespace.ID?
        var group = 0
        var item: Int
    }

    private var pressed: ID?
    private var hovered: ID?
    /// The item the pointer has just left. It may only be on its way into the submenu.
    private(set) var leaving: ID?
    /// The item whose submenu the pointer is in. It keeps its hover tint, because Material's sample
    /// gives an item and its submenu one `InteractionSource` between them.
    private(set) var entered: ID?

    var open: ID? { hovered ?? pressed }

    /// Pressing the item of a submenu that is open leaves it open, as on Android.
    mutating func press(_ id: ID) {
        self = ExpressiveSubmenus()
        pressed = id
    }

    /// The pointer has come to, or gone from, the submenu of an item.
    mutating func hoverSubmenu(of id: ID, _ isInside: Bool) {
        hover(id, isInside, opens: true)
        if isInside {
            entered = id
        } else if entered == id {
            entered = nil
        }
    }

    /// The pointer has come to, or gone from, an item.
    mutating func hover(_ id: ID, _ isInside: Bool, opens: Bool) {
        if isInside {
            leaving = nil
            entered = nil
            hovered = opens ? id : nil
        } else if hovered == id {
            leaving = id
        }
    }

    /// The pointer has been gone for long enough to have arrived somewhere else.
    mutating func settle(_ id: ID) {
        guard leaving == id else { return }
        leaving = nil
        hovered = nil
    }

    mutating func close() { self = ExpressiveSubmenus() }
}

/// Gives an item its submenu, which is another menu, opened from the whole width of the item.
struct ExpressiveSubmenuModifier: ViewModifier {
    @Environment(\.expressivePresentationIsVisible) private var isMenuVisible

    let item: ExpressiveMenuItem
    let palette: ExpressiveMenuColors
    let elevation: ExpressiveElevation
    let id: ExpressiveSubmenus.ID
    @Binding var submenus: ExpressiveSubmenus

    func body(content: Content) -> some View {
        if case let .submenu(groups) = item.kind {
            content
                .expressiveMenuPopup(
                    isPresented: Binding(
                        get: { submenus.open == id },
                        set: { if !$0 { submenus.close() } }
                    ),
                    // The menu under it stays in use, and pressing anything else there closes this.
                    style: .passthrough(isInteractive: true),
                    anchorPosition: .trailing
                ) {
                    ExpressiveMenu(groups: groups, elevation: elevation, colors: palette)
                        .onHover { submenus.hoverSubmenu(of: id, $0) }
                        // Those are the menu's this one opens from.
                        .environment(\.expressiveMenuWidth, nil)
                        .environment(\.expressiveMenuHighlight, ExpressiveMenuHighlight())
                }
                .onChange(of: isMenuVisible) { if !$0 { submenus.close() } }
                .task(id: submenus.leaving) {
                    guard submenus.leaving == id else { return }
                    try? await Task.sleep(nanoseconds: 150_000_000)
                    if !Task.isCancelled { submenus.settle(id) }
                }
        } else {
            content
        }
    }
}
