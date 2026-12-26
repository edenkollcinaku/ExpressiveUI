import SwiftUI

/// The corner arithmetic behind a segmented dropdown menu.
///
/// A menu is a stack of groups, and a group is a stack of items, and *both* stacks round their ends
/// and square their middles, at different radii. Compose spells this out as eight cached shapes
/// (`defaultMenuLeadingGroupShapes`, `defaultMenuMiddleItemShapes`, and so on) picked by
/// `MenuDefaults.groupShape(index:count:)` and `itemShape(index:count:)`.
enum ExpressiveMenuShapes {
    /// `outer` where the element at `index` of `count` faces the outside, `inner` where it faces a
    /// sibling.
    private static func run(
        index: Int, count: Int, outer: ExpressiveCorner, inner: ExpressiveCorner
    ) -> ExpressiveCornerShape {
        ExpressiveCornerShape(
            top: index == 0 ? outer : inner,
            bottom: index == count - 1 ? outer : inner
        )
    }

    /// 16 at the ends of the menu and 8 between groups. A group on its own is `ContainerShape`, 16
    /// all round.
    static func group(index: Int, count: Int, in corners: ExpressiveCornerScale) -> ExpressiveCornerShape {
        run(index: index, count: count, outer: corners.large, inner: corners.small)
    }

    /// `InactiveContainerShape`: what a group settles to once a pointer has left it.
    static func inactiveGroup(in corners: ExpressiveCornerScale) -> ExpressiveCornerShape {
        ExpressiveCornerShape(corners.small)
    }

    /// 12 at the ends of the group and 4 between items. An item on its own is the exception to the
    /// rule: `defaultMenuStandaloneItemShapes` is `ItemShape`, 4 all round.
    static func item(index: Int, count: Int, in corners: ExpressiveCornerScale) -> ExpressiveCornerShape {
        guard count > 1 else { return ExpressiveCornerShape(corners.extraSmall) }
        return run(index: index, count: count, outer: corners.medium, inner: corners.extraSmall)
    }

    /// `ItemSelectedShape`. On, an item leaves the run and is round on all four corners.
    static func selectedItem(in corners: ExpressiveCornerScale) -> ExpressiveCornerShape {
        ExpressiveCornerShape(corners.medium)
    }
}
