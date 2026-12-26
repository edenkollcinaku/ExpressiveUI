import SwiftUI

private struct ExpressiveContentColorKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

public extension EnvironmentValues {
    /// The colour text and icons are drawn in on whatever surface this view sits on. Compose's
    /// `LocalContentColor`. It is `onSurface`, the page's own, until a container says otherwise.
    ///
    /// A control with no container of its own takes its colour from here: a standard icon button in a
    /// top bar and the same button on a coloured card are the same call.
    var expressiveContentColor: Color {
        get { self[ExpressiveContentColorKey.self] ?? expressiveColors.onSurface }
        set { self[ExpressiveContentColorKey.self] = newValue }
    }
}

public extension View {
    /// Says what is legible on the surface these views sit on. Text and symbols are painted with it,
    /// and the controls that follow their surroundings take it too.
    func expressiveContentColor(_ color: Color) -> some View {
        foregroundStyle(color)
            .environment(\.expressiveContentColor, color)
    }
}
