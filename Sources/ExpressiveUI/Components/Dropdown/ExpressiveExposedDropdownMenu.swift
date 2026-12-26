import SwiftUI

public extension View {
    /// Opens an ``ExpressiveDropdownMenu`` from this text field. Compose's `ExposedDropdownMenuBox` with an
    /// `ExposedDropdownMenu` in it.
    ///
    /// ``ExpressiveDropdownField`` is this with the usual choices made. Use the modifier when the field or
    /// the items need more than it has parameters for:
    ///
    /// ```swift
    /// ExpressiveTextField("Assignee", text: .constant(assignee.name), isReadOnly: true) {
    ///     Avatar(assignee)
    /// } trailingIcon: {
    ///     ExpressiveDropdownIcon()
    /// }
    /// .expressiveExposedDropdownMenu(isExpanded: $isExpanded, items: people.map { person in
    ///     ExpressiveMenuItem("", supportingText: "\(person.role)") { assignee = person }
    ///         .labelContent { Text(verbatim: person.name) }
    /// })
    /// ```
    ///
    /// A tap anywhere on the field opens the menu and gives the field the focus, and another closes it. So
    /// does a touch outside, which the page gets as well. The menu is as wide as the field and goes under
    /// it, or over it if there is more room there. It never covers the field or the keyboard, and scrolls
    /// if it has to.
    ///
    /// The items are inset by 16 and set in `bodyLarge`, to line up with the field's own text, unless they
    /// say otherwise themselves.
    ///
    /// - Parameters:
    ///   - isEditable: Whether the field can be typed in. If it can, the space bar types a space. If not,
    ///     an ``ExpressiveTextField`` is read-only whatever it was told. `ExposedDropdownMenuAnchorType`.
    ///   - isMenuEnabled: False leaves the field to itself, and opening the menu to you.
    ///     `menuAnchor(enabled:)`. To disable the field as well, use `disabled(_:)`.
    ///   - matchesFieldWidth: Whether the menu is as wide as the field, or as its widest item.
    ///     `matchAnchorWidth`.
    ///   - maxHeight: The height to scroll at, if it is less than there is room for.
    ///   - labels: The words assistive technology is given.
    ///   - elevation: `MenuTokens.ContainerElevation`, level 2.
    ///   - colors: `.standard`, `.vibrant`, or either with some of its colours changed.
    ///   - shape: Nil is `MenuTokens.ContainerShape`, 4 all round.
    ///   - initialItem: The item to have in view when the menu opens, if there are too many to show
    ///     at once.
    func expressiveExposedDropdownMenu(
        isExpanded: Binding<Bool>,
        isEditable: Bool = false,
        isMenuEnabled: Bool = true,
        matchesFieldWidth: Bool = true,
        maxHeight: CGFloat? = nil,
        labels: ExpressiveDropdownLabels = ExpressiveDropdownLabels(),
        elevation: ExpressiveElevation = .level2,
        colors: ExpressiveMenuColors = .standard,
        shape: ExpressiveCornerShape? = nil,
        borderColor: Color? = nil,
        borderWidth: CGFloat = 1,
        initialItem: Int? = nil,
        items: [ExpressiveMenuItem]
    ) -> some View {
        modifier(
            ExpressiveDropdownModifier(
                isExpanded: isExpanded, isEditable: isEditable, isMenuEnabled: isMenuEnabled,
                matchesFieldWidth: matchesFieldWidth, maxHeight: maxHeight, labels: labels,
                menu: ExpressiveDropdownMenu(
                    items: items.map { $0.exposed() }, elevation: elevation, colors: colors, shape: shape,
                    borderColor: borderColor, borderWidth: borderWidth, initialItem: initialItem
                )
            )
        )
    }

    /// Opens a menu of your own making from this text field: an ``ExpressiveMenu`` for one in groups, or
    /// any other view. Compose's `Modifier.exposedDropdownSize`.
    ///
    /// The views are stacked, each as wide as the field. Together they scroll if there is not the room for
    /// them. See the other modifier for the parameters.
    func expressiveExposedDropdownMenu<Content: View>(
        isExpanded: Binding<Bool>,
        isEditable: Bool = false,
        isMenuEnabled: Bool = true,
        matchesFieldWidth: Bool = true,
        maxHeight: CGFloat? = nil,
        labels: ExpressiveDropdownLabels = ExpressiveDropdownLabels(),
        @ViewBuilder content: () -> Content
    ) -> some View {
        modifier(
            ExpressiveDropdownModifier(
                isExpanded: isExpanded, isEditable: isEditable, isMenuEnabled: isMenuEnabled,
                matchesFieldWidth: matchesFieldWidth, maxHeight: maxHeight, labels: labels,
                menu: ExpressiveDropdownContent(content: content())
            )
        )
    }
}

extension ExpressiveMenuItem {
    /// As `ExposedDropdownMenuDefaults.ItemContentPadding` and Material's samples have it.
    func exposed() -> ExpressiveMenuItem {
        var item = self
        item.contentPadding = contentPadding ?? EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)
        if let label = slots.label {
            item.slots.label = AnyView(label.expressiveFont(\.bodyLarge))
        } else {
            item.slots.label = AnyView(Text(label).expressiveTextStyle(\.bodyLarge))
        }
        return item
    }
}

private struct ExpressiveDropdownContent<Content: View>: View {
    @Environment(\.expressiveMenuWidth) private var fieldWidth

    let content: Content

    var body: some View {
        ExpressiveMenuScroll(shadowRoom: 8) {
            ExpressiveMenuColumn(width: fieldWidth) { content }
        }
    }
}

private struct ExpressiveDropdownModifier<Menu: View>: ViewModifier {
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @FocusState private var isFocused: Bool
    @State private var keyboard = ExpressiveDropdownKeyboard()
    @State private var press = ExpressiveDropdownPress()
    @State private var opener = ExpressiveDropdownAnchor.Part.field

    @Binding var isExpanded: Bool
    let isEditable: Bool
    let isMenuEnabled: Bool
    let matchesFieldWidth: Bool
    let maxHeight: CGFloat?
    let labels: ExpressiveDropdownLabels
    let menu: Menu

    func body(content: Content) -> some View {
        content
            .environment(\.expressiveDropdownAnchor, anchor)
            .environment(\.expressiveDropdownIsOpen, isExpanded)
            .focused($isFocused)
            .expressiveDropdownKeys(handle)
            // `BackHandler`. A menu that has the focus itself hears of it from its own window.
            .expressiveEscape(isActive: isExpanded && !takesFocus, hearsKey: !hearsKeys) { isExpanded = false }
            .overlay {
                ExpressiveOnScreen { probe }.accessibilityHidden(true)
            }
            // A tap is the field's as well, which puts the caret where it lands.
            .simultaneousGesture(
                TapGesture().onEnded { if !press.hasClosedTheMenu { toggle(.field) } },
                including: isMenuEnabled ? .all : .subviews
            )
            .expressiveMenuPopup(
                isPresented: $isExpanded,
                style: takesFocus ? .modal : .passthrough(isInteractive: true),
                dismiss: { isExpanded = false },
                onOutsidePress: { isExpanded = false },
                maxHeight: { min(ExpressiveDropdownPosition.maxHeight(in: $0), maxHeight ?? .infinity) },
                placement: ExpressiveDropdownPosition.placement
            ) {
                ExpressiveDropdownPopup(matchesFieldWidth: matchesFieldWidth, menu: menu) {
                    keyboard.rowsChanged(to: $0)
                }
                .environment(\.expressiveMenuHighlight, keyboard.highlight)
            }
            .onChange(of: isExpanded) { isExpanded in
                // An app may have opened it too, and Compose asks for the focus either way.
                if isExpanded { takeFocus() } else { keyboard.menuClosed() }
            }
            .onAppear { if isExpanded { takeFocus() } }
    }

    private func takeFocus() {
        #if canImport(UIKit)
        if !isEditable, !isFocused { press.endTyping() }
        #endif
        isFocused = true
    }

    /// Whether Escape gets here as the other keys do. A field that is not typed in has no focus in a row of a
    /// `List` on iOS.
    private var hearsKeys: Bool {
        #if os(macOS)
        true
        #else
        if #available(iOS 17.0, *) { isFocused } else { false }
        #endif
    }

    private var probe: ExpressiveDropdownProbe {
        ExpressiveDropdownProbe(press: press, isExpanded: isExpanded) { isExpanded = false }
    }

    private var anchor: ExpressiveDropdownAnchor? {
        guard isMenuEnabled else { return nil }
        return ExpressiveDropdownAnchor(
            isExpanded: isExpanded, isEditable: isEditable, labels: labels, toggle: toggle
        )
    }

    /// `popupPropertiesForAnchorType`. A menu that has the focus would take it from someone typing, so it
    /// only does when a screen reader has to be brought to it, and nothing is being typed.
    private var takesFocus: Bool { isVoiceOverOn && (!isEditable || opener == .icon) }

    private func toggle(_ part: ExpressiveDropdownAnchor.Part) {
        opener = part
        isExpanded.toggle()
    }

    private func handle(_ key: ExpressiveDropdownKeyboard.Key) -> Bool {
        // A menu that only the app opens is still one to go through and to close.
        guard isMenuEnabled || isExpanded else { return false }
        switch keyboard.press(key, isExpanded: isExpanded, isEditable: isEditable) {
        case .ignored: return false
        case .handled: break
        // A turn later: keys are asked about in the middle of an update, and an app may keep this in an
        // object that is not to be changed there.
        case .toggle:
            guard isMenuEnabled else { return false }
            DispatchQueue.main.async { toggle(.field) }
        case .close:
            DispatchQueue.main.async { isExpanded = false }
        }
        return true
    }
}

/// The menu as the popup has it: as wide as the field, and reporting its items for the keyboard.
private struct ExpressiveDropdownPopup<Menu: View>: View {
    @Environment(\.expressivePresentationAnchor) private var field

    let matchesFieldWidth: Bool
    let menu: Menu
    let onRowsChange: ([ExpressiveSubmenus.ID]) -> Void

    var body: some View {
        menu
            .environment(\.expressiveMenuWidth, matchesFieldWidth ? field.width : nil)
            .onPreferenceChange(ExpressiveMenuRowsKey.self) { rows in
                // Into the page from its popup, which may be in the middle of an update of its own.
                DispatchQueue.main.async { onRowsChange(rows) }
            }
    }
}
