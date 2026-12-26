import CoreGraphics

/// Where a bottom sheet can rest and where it goes next. Ported from the `draggableAnchors` blocks
/// of Compose's `BottomSheet.kt` and `BottomSheetScaffold.kt`.
enum ExpressiveSheetGeometry {
    typealias Anchors = ExpressiveDraggableAnchors<ExpressiveSheetValue>

    /// `BottomSheetDefaults.SheetMaxWidth`.
    static let maxWidth: CGFloat = 640
    /// `BottomSheetDefaults.SheetPeekHeight`.
    static let peekHeight: CGFloat = 56
    /// `BottomSheetDefaults.PositionalThreshold`: how far a slow drag has to come to count.
    static let positionalThreshold: CGFloat = 56
    /// `AnchoredDraggableMinFlingVelocity`, in points a second.
    static let velocityThreshold: CGFloat = 125
    /// `BottomSheetDefaults.BoundaryDampeningZone`.
    static let dampeningZone: CGFloat = 125
    /// `ViewConfiguration.maximumFlingVelocity`.
    static let maximumVelocity: CGFloat = 8000

    // MARK: A sheet over the page

    static func anchors(fullHeight: CGFloat, sheetHeight: CGFloat, enabled: Set<ExpressiveSheetValue>) -> Anchors {
        var anchors = Anchors()
        anchors.add(.hidden, at: fullHeight)
        if enabled.contains(.partiallyExpanded) {
            // Half the screen, or all of a sheet that is shorter than that.
            anchors.add(.partiallyExpanded, at: fullHeight - min(fullHeight / 2, sheetHeight))
        }
        if sheetHeight != 0 {
            anchors.add(.expanded, at: max(0, fullHeight - sheetHeight))
        }
        return anchors
    }

    /// Where a sheet that was at, or on its way to, `target` belongs once its anchors have moved.
    static func target(_ target: ExpressiveSheetValue, from old: Anchors, to new: Anchors) -> ExpressiveSheetValue {
        switch target {
        case .hidden:
            return .hidden
        case .partiallyExpanded:
            // A sheet that was showing all of itself goes on doing so when its content grows.
            let position = old.position(of: .partiallyExpanded)
            let showedEverything = position != nil && position == old.position(of: .expanded)
            if showedEverything, new.contains(.expanded) { return .expanded }
            if new.contains(.partiallyExpanded) { return .partiallyExpanded }
            return new.contains(.expanded) ? .expanded : .hidden
        case .expanded:
            return new.contains(.expanded) ? .expanded : .hidden
        }
    }

    /// The speed a sheet is let go of with, held back near the bottom of the screen so that a flick
    /// there does not send it off faster than the eye can follow.
    static func dampened(velocity: CGFloat, distanceToFloor: CGFloat?) -> CGFloat {
        let velocity = min(max(velocity, -maximumVelocity), maximumVelocity)
        guard velocity > 0, let distanceToFloor, distanceToFloor < dampeningZone else { return velocity }
        let factor = max(distanceToFloor, 0) / dampeningZone
        let dampened = velocity * factor * factor
        // What was a fling stays one.
        return velocity >= velocityThreshold ? max(dampened, velocityThreshold) : dampened
    }

    // MARK: A sheet in a scaffold

    static func scaffoldAnchors(
        layoutHeight: CGFloat,
        sheetHeight: CGFloat,
        peekHeight: CGFloat,
        enabled: Set<ExpressiveSheetValue>,
        isFirstLayout: Bool,
        restsPartiallyExpanded: Bool
    ) -> Anchors {
        var anchors = Anchors()
        // No peek at all is a place to rest only for a sheet that has nowhere else to be yet: the
        // peek height may still be on its way.
        let mayPeek = peekHeight > 0 || isFirstLayout || restsPartiallyExpanded
        if enabled.contains(.partiallyExpanded), mayPeek, peekHeight != sheetHeight {
            anchors.add(.partiallyExpanded, at: layoutHeight - peekHeight)
        }
        if sheetHeight == 0 || peekHeight == 0 || enabled.contains(.hidden) {
            anchors.add(.hidden, at: layoutHeight)
        }
        if sheetHeight > 0 {
            anchors.add(.expanded, at: layoutHeight - sheetHeight)
        }
        return anchors
    }

    static func scaffoldTarget(_ target: ExpressiveSheetValue, in anchors: Anchors) -> ExpressiveSheetValue {
        switch target {
        case .hidden:
            return target
        case .partiallyExpanded:
            return [.partiallyExpanded, .expanded, .hidden].first(where: anchors.contains) ?? target
        case .expanded:
            return anchors.contains(.expanded) ? .expanded : .hidden
        }
    }
}
