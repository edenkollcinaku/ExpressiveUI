import SwiftUI

/// One thing in a toolbar, an ``ExpressiveAppBarRow`` or an ``ExpressiveAppBarColumn``: what it looks
/// like there, and what stands for it in the menu when there is no room. Compose's `clickableItem`,
/// `toggleableItem` and `customItem`.
///
/// ```swift
/// ExpressiveDockedToolbar(items: [
///     .init(systemImage: "arrow.uturn.backward", label: "Undo") { undo() },
///     .init(systemImage: "plus", label: "Insert", variant: .filled, length: 56) { insert() },
///     .init(systemImage: "bold", label: "Bold", isOn: $isBold)
/// ])
/// ```
///
/// Identity is positional: an item is a description of a button, and a toolbar's buttons do not move
/// around.
public struct ExpressiveToolbarItem {
    public var systemImage: String
    /// Not on the button. It is the button's tooltip, its name in the menu, and what VoiceOver reads.
    public var label: LocalizedStringKey
    /// The name, however it was given.
    var name: Text { slots.label ?? Text(label) }
    /// How much weight the button carries.
    public var variant: ExpressiveIconButtonStyle.Variant
    /// How long the button's container is along the toolbar: its width in a horizontal one and its
    /// height in a vertical one. Nil is 40, a circle.
    public var length: CGFloat?
    public var isEnabled: Bool
    public var action: () -> Void

    /// Whether the item is on. Setting it makes a toggle of an item that was a plain action.
    public var isSelected: Bool {
        get { selection ?? false }
        set { selection = newValue }
    }

    /// Nil for an action, which is neither on nor off.
    var selection: Bool?
    var custom: (view: AnyView, menuItem: ExpressiveMenuItem)?
    var slots = Slots()

    /// Views standing in for the parameters.
    struct Slots {
        var label: Text?
        var icon: AnyView?
    }

    /// - Parameters:
    ///   - isSelected: Whether it is on, for an item that can be. Such an item is read out as a toggle
    ///     in either state. Nil is an action.
    ///   - variant: `.filled` for the one main action.
    ///   - length: See ``length``. Material's samples give the main action 64 in a floating toolbar and
    ///     56 in a docked one.
    public init(
        systemImage: String,
        label: LocalizedStringKey,
        isSelected: Bool? = nil,
        variant: ExpressiveIconButtonStyle.Variant = .standard,
        length: CGFloat? = nil,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.label = label
        self.variant = variant
        self.length = length
        self.isEnabled = isEnabled
        self.action = action
        selection = isSelected
    }

    /// An item that turns `isOn` over.
    public init(
        systemImage: String,
        label: LocalizedStringKey,
        isOn: Binding<Bool>,
        variant: ExpressiveIconButtonStyle.Variant = .standard,
        length: CGFloat? = nil,
        isEnabled: Bool = true
    ) {
        self.init(
            systemImage: systemImage, label: label, isSelected: isOn.wrappedValue,
            variant: variant, length: length, isEnabled: isEnabled
        ) { isOn.wrappedValue.toggle() }
    }

    /// A view of your own.
    ///
    /// ```swift
    /// .custom(menuItem: .init("Text colour") { pickColour() }) {
    ///     Button("Text colour", systemImage: "textformat") { pickColour() }
    ///         .buttonStyle(.expressiveIcon(.tonal))
    /// }
    /// ```
    ///
    /// - Parameter menuItem: What stands for it in the menu. A divider if it is nothing to choose.
    public static func custom<Content: View>(
        menuItem: ExpressiveMenuItem, @ViewBuilder content: () -> Content
    ) -> ExpressiveToolbarItem {
        var item = ExpressiveToolbarItem(systemImage: "", label: "", action: {})
        item.custom = (AnyView(content()), menuItem)
        return item
    }

    /// Uses `content` in place of the label, wherever that is: in the menu, in the tooltip, and read out.
    /// For text that is not a localised key.
    public func labelContent(_ content: () -> Text) -> ExpressiveToolbarItem {
        var item = self
        item.slots.label = content()
        return item
    }

    /// Draws `content` where the icon goes, in a box of 24.
    public func iconContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveToolbarItem {
        var item = self
        item.slots.icon = AnyView(content())
        return item
    }

    /// What is drawn on the button.
    var icon: AnyView { slots.icon ?? AnyView(ExpressiveToolbarSymbol(name: systemImage)) }

    /// The container's, in a toolbar that runs along `axis`.
    func size(along axis: Axis) -> CGSize {
        let across = ExpressiveToolbarMetrics.buttonSize
        let length = length.map { $0.isFinite ? max($0, 0) : across } ?? across
        return axis.size(length, across)
    }

    /// What the button leaves free of a touch target of `minimum`. Nil for a view of your own.
    func inset(in minimum: CGFloat, along axis: Axis) -> CGSize? {
        guard custom == nil else { return nil }
        let size = size(along: axis)
        return CGSize(width: max(minimum - size.width, 0) / 2, height: max(minimum - size.height, 0) / 2)
    }

    /// The item as a row of the menu. The text by itself, as in Compose: with some icons there and
    /// others not, the texts would start in two places.
    var menuItem: ExpressiveMenuItem {
        if let custom { return custom.menuItem }
        let item = ExpressiveMenuItem(label, isEnabled: isEnabled, action: action)
        return slots.label.map { label in item.labelContent { label } } ?? item
    }
}

/// A symbol on a button. SwiftUI reads a tick out as "selected", which an action never is, and a toggle
/// says by itself.
struct ExpressiveToolbarSymbol: View {
    let name: String

    var body: some View { Image(systemName: name).accessibilityRemoveTraits(.isSelected) }
}
