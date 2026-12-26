import SwiftUI

/// One row of a menu.
///
/// Compose has three kinds, `DropdownMenuItem`, `CheckableDropdownMenuItem` and
/// `SelectableDropdownMenuItem`, and so does this, chosen by the initialiser you call. A checkable
/// item owns a binding, a selectable one is told whether it is the chosen one, and both fill with
/// the third accent while they are on. A fourth kind opens a submenu beside itself.
///
/// The text and the symbols are parameters. A view of your own goes in a slot instead, and replaces
/// the parameter it stands for:
///
/// ```swift
/// ExpressiveMenuItem("", systemImage: "person") { open(person) }
///     .labelContent { Text(verbatim: person.name) }
///     .trailingContent { Badge(person.unread) }
/// ```
///
/// Identity is positional. See ``ExpressiveFABMenuItem`` for why these carry no `id`.
public struct ExpressiveMenuItem {
    public var label: LocalizedStringKey
    public var systemImage: String?
    /// The icon that replaces `systemImage` while the item is on. `checkedLeadingIcon`.
    public var checkedSystemImage: String?
    /// A second line under the label, in `bodyMedium`.
    public var supportingText: LocalizedStringKey?
    /// Text at the trailing edge: a shortcut, a count, a state.
    public var trailingText: LocalizedStringKey?
    /// An icon at the trailing edge, after `trailingText` if there is one.
    public var trailingSystemImage: String?
    /// The icon that replaces `trailingSystemImage` while the item is on.
    public var checkedTrailingSystemImage: String?
    public var isEnabled: Bool
    /// Whether choosing the item closes the menu it is in. Compose leaves this to each `onClick`.
    /// Here an action and a choice close it unless told otherwise, because they are decisions and
    /// the menu has served its purpose, and a checkable item does not, because closing after every
    /// tick would make setting two of them a chore.
    public var dismissesMenu: Bool
    /// Whether an item with no icon of its own shows a checkmark while it is on.
    public var showsCheckmark: Bool

    /// Colours for this item alone. Nil takes the group's.
    public var colors: ExpressiveMenuColors?
    /// The item's corners while it is off. Nil takes them from its place in the run.
    public var shape: ExpressiveCornerShape?
    /// The item's corners while it is on. Nil is `ItemSelectedShape`, 12 all round.
    public var checkedShape: ExpressiveCornerShape?
    /// Nil is 12 all round, or 12 at the sides for a row of an ``ExpressiveDropdownMenu``.
    public var contentPadding: EdgeInsets?

    enum Kind {
        case action(() -> Void)
        case checkable(Binding<Bool>)
        case selectable(isSelected: Bool, action: () -> Void)
        case submenu([ExpressiveMenuGroup])
        case divider
        case custom(AnyView)
    }

    /// Views standing in for the parameter of the same name.
    struct Slots {
        var label: AnyView?
        var supporting: AnyView?
        var leading: AnyView?
        var checkedLeading: AnyView?
        var trailing: AnyView?
    }

    let kind: Kind
    var slots = Slots()

    private init(kind: Kind, label: LocalizedStringKey = "") {
        self.kind = kind
        self.label = label
        isEnabled = true
        dismissesMenu = true
        showsCheckmark = true
    }

    /// A plain item. Compose's `DropdownMenuItem`.
    public init(
        _ label: LocalizedStringKey,
        systemImage: String? = nil,
        supportingText: LocalizedStringKey? = nil,
        trailingText: LocalizedStringKey? = nil,
        trailingSystemImage: String? = nil,
        isEnabled: Bool = true,
        dismissesMenu: Bool = true,
        action: @escaping () -> Void
    ) {
        self.init(kind: .action(action), label: label)
        self.systemImage = systemImage
        self.supportingText = supportingText
        self.trailingText = trailingText
        self.trailingSystemImage = trailingSystemImage
        self.isEnabled = isEnabled
        self.dismissesMenu = dismissesMenu
    }

    /// An item that carries a checked state. `CheckableDropdownMenuItem`.
    public init(
        _ label: LocalizedStringKey,
        systemImage: String? = nil,
        checkedSystemImage: String? = nil,
        supportingText: LocalizedStringKey? = nil,
        trailingText: LocalizedStringKey? = nil,
        trailingSystemImage: String? = nil,
        checkedTrailingSystemImage: String? = nil,
        isEnabled: Bool = true,
        showsCheckmark: Bool = true,
        dismissesMenu: Bool = false,
        isOn: Binding<Bool>
    ) {
        self.init(kind: .checkable(isOn), label: label)
        self.systemImage = systemImage
        self.checkedSystemImage = checkedSystemImage
        self.supportingText = supportingText
        self.trailingText = trailingText
        self.trailingSystemImage = trailingSystemImage
        self.checkedTrailingSystemImage = checkedTrailingSystemImage
        self.isEnabled = isEnabled
        self.showsCheckmark = showsCheckmark
        self.dismissesMenu = dismissesMenu
    }

    /// An item that is one choice out of several. `SelectableDropdownMenuItem`.
    public init(
        _ label: LocalizedStringKey,
        systemImage: String? = nil,
        checkedSystemImage: String? = nil,
        supportingText: LocalizedStringKey? = nil,
        trailingText: LocalizedStringKey? = nil,
        trailingSystemImage: String? = nil,
        checkedTrailingSystemImage: String? = nil,
        isEnabled: Bool = true,
        showsCheckmark: Bool = true,
        dismissesMenu: Bool = true,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.init(kind: .selectable(isSelected: isSelected, action: action), label: label)
        self.systemImage = systemImage
        self.checkedSystemImage = checkedSystemImage
        self.supportingText = supportingText
        self.trailingText = trailingText
        self.trailingSystemImage = trailingSystemImage
        self.checkedTrailingSystemImage = checkedTrailingSystemImage
        self.isEnabled = isEnabled
        self.showsCheckmark = showsCheckmark
        self.dismissesMenu = dismissesMenu
    }

    /// An item that opens another menu beside this one and leaves this one open. Compose builds it
    /// from a second `DropdownMenuPopup` at `MenuAnchorPosition.End`.
    ///
    /// It carries an arrow at its trailing edge unless `trailingSystemImage` says otherwise.
    public init(
        _ label: LocalizedStringKey,
        systemImage: String? = nil,
        supportingText: LocalizedStringKey? = nil,
        trailingText: LocalizedStringKey? = nil,
        trailingSystemImage: String? = nil,
        isEnabled: Bool = true,
        submenu: [ExpressiveMenuGroup]
    ) {
        self.init(kind: .submenu(submenu), label: label)
        self.systemImage = systemImage
        self.supportingText = supportingText
        self.trailingText = trailingText
        self.trailingSystemImage = trailingSystemImage
        self.isEnabled = isEnabled
    }

    /// A rule between two items. It does not count towards the corners of the run it is in.
    public static var divider: ExpressiveMenuItem { ExpressiveMenuItem(kind: .divider) }

    /// A view of your own in the run of items, as wide as the menu. Like a divider, it does not
    /// count towards the corners.
    public static func custom<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveMenuItem {
        ExpressiveMenuItem(kind: .custom(AnyView(content())))
    }

    /// Draws `content` where the label goes. Set in `labelLarge` unless it says otherwise.
    public func labelContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveMenuItem {
        with(\.label, content())
    }

    /// Draws `content` under the label. Set in `bodyMedium` unless it says otherwise.
    public func supportingContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveMenuItem {
        with(\.supporting, content())
    }

    /// Draws `content` at the leading edge, in at least the width of an icon.
    public func leadingContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveMenuItem {
        with(\.leading, content())
    }

    /// Draws `content` at the leading edge while the item is on. `checkedLeadingIcon`. Given without
    /// any other leading icon, it opens and closes with the item.
    public func checkedLeadingContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveMenuItem {
        with(\.checkedLeading, content())
    }

    /// Draws `content` at the trailing edge, in place of both the trailing text and icon.
    /// `trailingContent`.
    public func trailingContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveMenuItem {
        with(\.trailing, content())
    }

    private func with<Content: View>(
        _ slot: WritableKeyPath<Slots, AnyView?>, _ content: Content
    ) -> ExpressiveMenuItem {
        var item = self
        item.slots[keyPath: slot] = AnyView(content)
        return item
    }

    var isChecked: Bool {
        switch kind {
        case let .checkable(binding): return binding.wrappedValue
        case let .selectable(isSelected, _): return isSelected
        case .action, .submenu, .divider, .custom: return false
        }
    }

    /// Whether the item can be on at all.
    var isToggle: Bool {
        switch kind {
        case .checkable, .selectable: return true
        case .action, .submenu, .divider, .custom: return false
        }
    }

    /// Whether the item takes a place in the run, and so has corners of its own.
    var isRow: Bool {
        switch kind {
        case .divider, .custom: return false
        case .action, .checkable, .selectable, .submenu: return true
        }
    }

    func activate() {
        switch kind {
        case let .action(action): action()
        case let .checkable(binding): binding.wrappedValue.toggle()
        case let .selectable(_, action): action()
        case .submenu, .divider, .custom: break
        }
    }
}

/// A run of related items inside a menu, on a surface of its own, with an optional label above
/// them. Compose's `DropdownMenuGroup`.
///
/// Identity is positional. See ``ExpressiveFABMenuItem`` for why these carry no `id`.
public struct ExpressiveMenuGroup {
    public var label: LocalizedStringKey?
    public var items: [ExpressiveMenuItem]
    /// Whether a rule is drawn under the label.
    public var showsDivider: Bool

    /// Colours for this group alone. Nil takes the menu's.
    public var colors: ExpressiveMenuColors?
    /// How far this group floats. Nil takes the menu's.
    public var elevation: ExpressiveElevation?
    public var borderColor: Color?
    public var borderWidth: CGFloat = 1
    /// The group's corners. Nil takes them from its place in the menu.
    public var shape: ExpressiveCornerShape?
    /// Its corners once a pointer has been over it and left. Nil is `InactiveContainerShape`, 8 all
    /// round.
    public var inactiveShape: ExpressiveCornerShape?
    /// Nil is `DropdownMenuGroupContentPadding`, 2 above and below.
    public var contentPadding: EdgeInsets?

    var labelView: AnyView?

    public init(
        _ label: LocalizedStringKey? = nil,
        items: [ExpressiveMenuItem],
        showsDivider: Bool = true
    ) {
        self.label = label
        self.items = items
        self.showsDivider = showsDivider
    }

    /// Draws `content` where the label goes. Set in `labelLarge` unless it says otherwise.
    public func labelContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveMenuGroup {
        var group = self
        group.labelView = AnyView(content())
        return group
    }
}
