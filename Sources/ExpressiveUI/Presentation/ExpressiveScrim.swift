import SwiftUI

/// The dimming over a page while something lies on top of it. Compose's `Scrim`.
///
/// ```swift
/// ZStack(alignment: .bottom) {
///     page
///     ExpressiveScrim("Close player", isVisible: isPlayerOpen) { isPlayerOpen = false }
///     if isPlayerOpen { player }
/// }
/// ```
///
/// Modal sheets, drawers and dialogs bring their own. This is that one, for what you lay over a page
/// yourself. It covers all the room it is given, safe areas included.
public struct ExpressiveScrim: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveMotion) private var motion

    private let label: LocalizedStringKey?
    /// Nil for one that is told how dark to be, which animates only when the caller does.
    private let isVisible: Bool?
    private let opacity: Double
    private let color: Color?
    private let action: (() -> Void)?

    /// A scrim that fades in and out, on the theme's `defaultEffects` as a modal sheet's does.
    ///
    /// - Parameters:
    ///   - label: What a tap on it does, for VoiceOver, which finds it after everything else. Without one
    ///     VoiceOver does not find it at all, so leave it out only where something else does the same.
    ///   - color: What the page is covered with, opacity included. `scrim` at 32% unless you say otherwise.
    ///   - action: What a tap does. Left out, it does nothing but keep the touch from the page. Nil lets
    ///     touches through, as a scrim that is not visible does.
    public init(
        _ label: LocalizedStringKey? = nil,
        isVisible: Bool,
        color: Color? = nil,
        action: (() -> Void)? = {}
    ) {
        self.label = label
        self.isVisible = isVisible
        opacity = isVisible ? 1 : 0
        self.color = color
        self.action = action
    }

    /// A scrim that is as dark as it is told to be, for one that follows a finger.
    ///
    /// - Parameter opacity: How much of `color` there is, from 0 to 1.
    public init(
        _ label: LocalizedStringKey? = nil,
        opacity: Double = 1,
        color: Color? = nil,
        action: (() -> Void)? = {}
    ) {
        self.label = label
        isVisible = nil
        self.opacity = opacity > 0 ? min(opacity, 1) : 0
        self.color = color
        self.action = action
    }

    public var body: some View {
        let isActive = action != nil && opacity > 0
        // `ScrimTokens.ContainerOpacity`.
        (color ?? colors.scrim.opacity(0.32))
            .opacity(opacity)
            .animation(motion.defaultEffects, value: isVisible)
            .contentShape(Rectangle())
            .onTapGesture { action?() }
            .allowsHitTesting(isActive)
            .accessibilityElement()
            .accessibilityLabel(label.map { Text($0) } ?? Text(verbatim: ""))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action?() }
            // `traversalIndex`.
            .accessibilitySortPriority(-1)
            .expressiveAccessibilityHidden(!isActive || label == nil)
            // Last, so that a tap beside the home indicator is one on the scrim as well.
            .ignoresSafeArea()
    }
}
