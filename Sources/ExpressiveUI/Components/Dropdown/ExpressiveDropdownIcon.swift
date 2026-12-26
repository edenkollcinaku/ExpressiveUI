import SwiftUI

/// The arrow at the end of a text field that a menu opens from: down while the menu is shut, up while
/// it is open. Compose's `ExposedDropdownMenuDefaults.TrailingIcon`.
///
/// Put it in the trailing slot. It finds out by itself whether the menu is open:
///
/// ```swift
/// ExpressiveTextField("Size", text: $size) {
/// } trailingIcon: {
///     ExpressiveDropdownIcon()
/// }
/// .expressiveExposedDropdownMenu(isExpanded: $isExpanded, isEditable: true, items: items)
/// ```
///
/// In a field that can be typed in it is a button to assistive technology, which is how someone opens
/// the menu who does not want to type. Compose asks for a second `menuAnchor`, a `SecondaryEditable` one,
/// to do that.
public struct ExpressiveDropdownIcon: View {
    @Environment(\.expressiveDropdownAnchor) private var anchor
    @Environment(\.expressiveDropdownIsOpen) private var isOpen

    public init() {}

    public var body: some View {
        if let anchor, anchor.isEditable {
            arrow
                .accessibilityElement()
                .accessibilityLabel(anchor.labels.toggle)
                .accessibilityValue(anchor.state)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { anchor.toggle(.icon) }
        } else {
            arrow.accessibilityHidden(true)
        }
    }

    private var arrow: some View {
        ExpressiveDropdownArrow()
            .fill()
            .frame(width: ExpressiveTextFieldMetrics.iconSize, height: ExpressiveTextFieldMetrics.iconSize)
            // Turned over at once, as `Modifier.rotate` does it.
            .rotationEffect(.degrees(isOpen ? 180 : 0))
            .transaction { $0.animation = nil }
    }
}

/// `Icons.Filled.ArrowDropDown`: `M7,10l5,5 5,-5z` on a 24 square.
private struct ExpressiveDropdownArrow: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 24
        return Path { path in
            path.move(to: CGPoint(x: rect.minX + 7 * unit, y: rect.minY + 10 * unit))
            path.addLine(to: CGPoint(x: rect.minX + 12 * unit, y: rect.minY + 15 * unit))
            path.addLine(to: CGPoint(x: rect.minX + 17 * unit, y: rect.minY + 10 * unit))
            path.closeSubpath()
        }
    }
}
