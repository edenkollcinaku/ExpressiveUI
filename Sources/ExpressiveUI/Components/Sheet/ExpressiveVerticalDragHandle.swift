import SwiftUI

/// The handle on the edge between two panes, which grows while it is held. Compose's
/// `VerticalDragHandle`.
///
/// It draws and says what is being done to it, and the page does the moving:
///
/// ```swift
/// @State private var paneWidth: CGFloat = 200
/// @GestureState private var isDragged = false
///
/// ExpressiveVerticalDragHandle(isDragged: isDragged)
///     .gesture(
///         DragGesture(coordinateSpace: .global)
///             .updating($isDragged) { _, isDragged, _ in isDragged = true }
///             .onChanged { paneWidth = start + $0.translation.width }
///     )
/// ```
///
/// Put a label and an `accessibilityAdjustableAction` on it, so the panes can be resized without
/// dragging: only the page knows what they are.
public struct ExpressiveVerticalDragHandle: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var contentColor
    @Environment(\.expressiveCorners) private var corners
    @State private var isPressed = false

    private let isDragged: Bool
    private let sizes: ExpressiveDragHandleSizes
    private let handleColors: ExpressiveDragHandleColors
    private let shapes: ExpressiveDragHandleShapes

    /// - Parameter isDragged: Whether the handle is being dragged, as opposed to only held.
    public init(
        isDragged: Bool = false,
        sizes: ExpressiveDragHandleSizes = ExpressiveDragHandleSizes(),
        colors: ExpressiveDragHandleColors = ExpressiveDragHandleColors(),
        shapes: ExpressiveDragHandleShapes = ExpressiveDragHandleShapes()
    ) {
        self.isDragged = isDragged
        self.sizes = sizes
        self.handleColors = colors
        self.shapes = shapes
    }

    public var body: some View {
        let state = ExpressiveDragHandleState(isPressed: isPressed, isDragged: isDragged)
        let size = sizes.size(in: state)
        let shape = shapes.shape(in: state, corners: corners)
        shape
            .fill(handleColors.color(in: state, scheme: colors))
            .frame(width: size.width, height: size.height)
            .expressiveStateLayer(contentColor, in: shape, isPressed: isPressed, isDragged: isDragged)
            .expressiveInteractiveSize()
            .contentShape(Rectangle())
            .modifier(ExpressiveResizePointer())
            // Compose's `pressable`. Not a button, which on a Mac keeps the drag that the page has put
            // on the handle to itself. This is a press that never comes to anything, so it is in
            // nobody's way.
            .onLongPressGesture(minimumDuration: .infinity, maximumDistance: 8) {} onPressingChanged: { isPressed = $0 }
            .accessibilityElement()
    }
}

/// The pointer that a Mac has over anything that is dragged sideways to resize it.
private struct ExpressiveResizePointer: ViewModifier {
    func body(content: Content) -> some View {
        #if canImport(AppKit)
        content.onContinuousHover { phase in
            switch phase {
            case .active: NSCursor.resizeLeftRight.set()
            case .ended: NSCursor.arrow.set()
            }
        }
        #else
        content
        #endif
    }
}

/// What a vertical drag handle is going through. A drag wins over the press it began with.
enum ExpressiveDragHandleState: Equatable {
    case resting, pressed, dragged

    init(isPressed: Bool, isDragged: Bool) {
        self = isDragged ? .dragged : isPressed ? .pressed : .resting
    }
}

/// The sizes of an ``ExpressiveVerticalDragHandle``. Compose's `DragHandleSizes`, with
/// `DragHandleTokens`' values.
public struct ExpressiveDragHandleSizes: Equatable, Sendable {
    public var size: CGSize
    public var pressedSize: CGSize
    public var draggedSize: CGSize

    public init(
        size: CGSize = CGSize(width: 4, height: 48),
        pressedSize: CGSize = CGSize(width: 12, height: 52),
        draggedSize: CGSize = CGSize(width: 12, height: 52)
    ) {
        self.size = size
        self.pressedSize = pressedSize
        self.draggedSize = draggedSize
    }

    func size(in state: ExpressiveDragHandleState) -> CGSize {
        switch state {
        case .resting: return size
        case .pressed: return pressedSize
        case .dragged: return draggedSize
        }
    }
}

/// The colours of an ``ExpressiveVerticalDragHandle``. A nil one comes from the theme.
public struct ExpressiveDragHandleColors: Equatable, Sendable {
    /// `outline`.
    public var color: Color?
    /// `onSurface`.
    public var pressedColor: Color?
    /// `onSurface`.
    public var draggedColor: Color?

    public init(color: Color? = nil, pressedColor: Color? = nil, draggedColor: Color? = nil) {
        self.color = color
        self.pressedColor = pressedColor
        self.draggedColor = draggedColor
    }

    func color(in state: ExpressiveDragHandleState, scheme: ExpressiveColors) -> Color {
        switch state {
        case .resting: return color ?? scheme.outline
        case .pressed: return pressedColor ?? scheme.onSurface
        case .dragged: return draggedColor ?? scheme.onSurface
        }
    }
}

/// The shapes of an ``ExpressiveVerticalDragHandle``. A nil one comes from the theme.
public struct ExpressiveDragHandleShapes: Equatable, Sendable {
    /// A full corner.
    public var shape: ExpressiveCornerShape?
    /// The medium corner.
    public var pressedShape: ExpressiveCornerShape?
    /// The medium corner.
    public var draggedShape: ExpressiveCornerShape?

    public init(
        shape: ExpressiveCornerShape? = nil,
        pressedShape: ExpressiveCornerShape? = nil,
        draggedShape: ExpressiveCornerShape? = nil
    ) {
        self.shape = shape
        self.pressedShape = pressedShape
        self.draggedShape = draggedShape
    }

    func shape(in state: ExpressiveDragHandleState, corners: ExpressiveCornerScale) -> ExpressiveCornerShape {
        switch state {
        case .resting: return shape ?? ExpressiveCornerShape(.full)
        case .pressed: return pressedShape ?? ExpressiveCornerShape(corners.medium)
        case .dragged: return draggedShape ?? ExpressiveCornerShape(corners.medium)
        }
    }
}
