import SwiftUI

/// The bar at the top of a bottom sheet that says it can be dragged. Compose's
/// `BottomSheetDefaults.DragHandle`.
///
/// Every sheet has one unless it is given something else. It is 48pt high with the space above and
/// below it, and that is the sheet's top padding.
public struct ExpressiveSheetDragHandle: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveCorners) private var corners

    /// `DragHandleVerticalPadding`.
    static let verticalPadding: CGFloat = 22

    private let width: CGFloat
    private let height: CGFloat
    private let shape: ExpressiveCornerShape?
    private let color: Color?

    /// - Parameters:
    ///   - width: `SheetBottomTokens.DockedDragHandleWidth`.
    ///   - height: `SheetBottomTokens.DockedDragHandleHeight`.
    ///   - shape: Defaults to the theme's extra large corner, which makes a pill of a bar this thin.
    ///   - color: Defaults to `onSurfaceVariant`.
    public init(
        width: CGFloat = 32,
        height: CGFloat = 4,
        shape: ExpressiveCornerShape? = nil,
        color: Color? = nil
    ) {
        self.width = width
        self.height = height
        self.shape = shape
        self.color = color
    }

    public var body: some View {
        (shape ?? ExpressiveCornerShape(corners.extraLarge))
            .fill(color ?? colors.onSurfaceVariant)
            .frame(width: width, height: height)
            .padding(.vertical, Self.verticalPadding)
    }
}

/// What a bottom sheet says to VoiceOver. The defaults are Compose's own strings.
public struct ExpressiveSheetLabels {
    /// The sheet itself.
    public var sheet: LocalizedStringKey
    public var dragHandle: LocalizedStringKey
    public var expand: LocalizedStringKey
    public var collapse: LocalizedStringKey
    public var dismiss: LocalizedStringKey
    /// The dimmed page behind a modal sheet, which closes it.
    public var scrim: LocalizedStringKey

    public init(
        sheet: LocalizedStringKey = "Bottom Sheet",
        dragHandle: LocalizedStringKey = "Drag handle",
        expand: LocalizedStringKey = "Expand bottom sheet",
        collapse: LocalizedStringKey = "Collapse bottom sheet",
        dismiss: LocalizedStringKey = "Dismiss bottom sheet",
        scrim: LocalizedStringKey = "Close sheet"
    ) {
        self.sheet = sheet
        self.dragHandle = dragHandle
        self.expand = expand
        self.collapse = collapse
        self.dismiss = dismiss
        self.scrim = scrim
    }
}

/// The handle as a button: it steps the sheet through its positions for anyone who cannot drag.
struct ExpressiveSheetHandleButton<Handle: View>: View {
    @Environment(\.expressiveColors) private var colors
    @ObservedObject var state: ExpressiveSheetState
    let labels: ExpressiveSheetLabels
    let contentColor: Color
    let press: () -> Void
    /// The named actions, or nil for the ones the sheet does not have at the moment.
    let expand: (() -> Void)?
    let collapse: (() -> Void)?
    let dismiss: (() -> Void)?
    let handle: Handle

    var body: some View {
        Button(action: press) { handle }
            .buttonStyle(
                ExpressivePressStyle { label, isPressed in
                    label
                        .expressiveStateLayer(contentColor, in: Rectangle(), isPressed: isPressed)
                        .frame(minWidth: 48)
                        .contentShape(Rectangle())
                }
            )
            .accessibilityLabel(Text(labels.dragHandle))
            .expressiveTooltip(labels.dragHandle)
            .accessibilityActions {
                if let expand { Button(labels.expand, action: expand) }
                if let collapse { Button(labels.collapse, action: collapse) }
                if let dismiss { Button(labels.dismiss, action: dismiss) }
            }
    }
}
