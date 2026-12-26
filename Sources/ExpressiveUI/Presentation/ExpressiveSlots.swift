import SwiftUI

extension View {
    /// A scroll view with nothing to scroll stays still, where the platform can be told so.
    @ViewBuilder func expressiveBouncesOnlyWhenScrollable() -> some View {
        if #available(iOS 16.4, macOS 13.3, *) {
            scrollBounceBehavior(.basedOnSize)
        } else {
            self
        }
    }
}

/// The text button in a slot of a dialog, a tooltip or a snackbar, in the slot's own content colour.
///
/// Compose fills those slots with its plain `TextButton`: 12 at the sides, and a pill that stays one
/// while it is held. `.expressive(.text)` is the button in Expressive's sizes, which is wider and
/// changes its corners.
struct ExpressiveSlotButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(label: configuration.label, isPressed: configuration.isPressed)
    }

    private struct Face: View {
        @Environment(\.expressiveColors) private var colors
        @Environment(\.expressiveContentColor) private var contentColor
        @Environment(\.isEnabled) private var isEnabled

        let label: Configuration.Label
        let isPressed: Bool

        var body: some View {
            let disabled = colors.onSurfaceVariant.opacity(ExpressiveStateOpacity.disabledContent)
            let color = isEnabled ? contentColor : disabled
            ZStack {
                // `ButtonDefaults.MinWidth` and `MinHeight`, behind the label: as a frame around it they
                // would let a crowded row squeeze the button under its own words.
                Color.clear.frame(width: 58, height: 40)
                HStack(spacing: 8) { label }
                    .expressiveSlotTextStyle(\.labelLarge)
                    .multilineTextAlignment(.leading)
                    // `TextButtonContentPadding`.
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            }
            .expressiveContentColor(color)
            .expressiveStateLayer(color, in: ExpressiveCornerShape(.full), isPressed: isPressed, isEnabled: isEnabled)
            .expressiveInteractiveSize()
        }
    }
}

/// A slot whose text buttons run their action and then send away what they are in: an alert, a tooltip.
///
/// Compose leaves closing to the caller, which there is one line in the same lambda. Here the action
/// is the button's and the alert is the modifier's, and SwiftUI's own alert closes by itself.
struct ExpressiveDismissingButtons<Content: View>: View {
    let dismiss: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        _VariadicView.Tree(Slot()) { content }
            .buttonStyle(ExpressiveDismissingButtonStyle(dismiss: dismiss))
    }

    /// VoiceOver and a keyboard shortcut press the button that was written in the slot, never the one its
    /// style draws, and would run the action without closing anything. Only from outside that button can
    /// they be told otherwise. A button with a style of its own has no press here, and closes nothing.
    private struct Slot: _VariadicView_MultiViewRoot {
        func body(children: _VariadicView.Children) -> some View {
            ForEach(children) { child in
                if let press = child[ExpressiveDismissingPressKey.self] {
                    child
                        .accessibilityAction { press.action.run() }
                        // Of two buttons with one shortcut the first in the tree has it.
                        .background { if let shortcut = press.shortcut { shortcutButton(shortcut, action: press.action) } }
                } else {
                    child
                }
            }
        }

        private func shortcutButton(_ shortcut: KeyboardShortcut, action: ExpressiveDismissingPress.Action) -> some View {
            // `hidden()` and not `accessibilityHidden(_:)`, which leaves VoiceOver a button with no name.
            Button { action.run() } label: { Color.clear }
                .buttonStyle(ExpressivePressStyle { label, _ in label })
                .keyboardShortcut(shortcut)
                .hidden()
        }
    }
}

/// The action and the closing together, handed out of a button to the slot around it. A trait and not
/// a preference, since a preference would also come out of a stack with several buttons in it.
private struct ExpressiveDismissingPress {
    /// By reference: SwiftUI does not always hear that only what a button does has changed, and would go
    /// on running what it did before.
    final class Action {
        var run: () -> Void = {}
    }

    let action: Action
    /// Nil too for a button that is disabled.
    let shortcut: KeyboardShortcut?
}

private struct ExpressiveDismissingPressKey: _ViewTraitKey {
    static let defaultValue: ExpressiveDismissingPress? = nil
}

private struct ExpressiveDismissingButtonStyle: PrimitiveButtonStyle {
    let dismiss: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, dismiss: dismiss)
    }

    private struct Face: View {
        @Environment(\.expressivePresentationIsVisible) private var isVisible
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.keyboardShortcut) private var shortcut
        @State private var action = ExpressiveDismissingPress.Action()
        let configuration: Configuration
        let dismiss: () -> Void

        var body: some View {
            action.run = {
                // What is on its way out has been answered: a second tap must not answer it again.
                guard isEnabled, isVisible else { return }
                configuration.trigger()
                dismiss()
            }
            return Button(role: configuration.role) { action.run() } label: { configuration.label }
                .buttonStyle(ExpressiveSlotButtonStyle())
                ._trait(
                    ExpressiveDismissingPressKey.self,
                    ExpressiveDismissingPress(action: action, shortcut: isEnabled ? shortcut : nil)
                )
        }
    }
}

/// `paddingFromBaseline`: so much space from the top edge to the first line's baseline, and so much
/// from the last line's to the bottom, whatever the font makes of its lines. What has no text in it has
/// no baseline either, and the whole space is over it.
struct ExpressiveBaselinePadding: Layout {
    var top: CGFloat?
    var bottom: CGFloat?

    private func insets(of text: ViewDimensions) -> (top: CGFloat, bottom: CGFloat) {
        (
            top.map { max($0 - (text[explicit: .firstTextBaseline] ?? 0), 0) } ?? 0,
            bottom.map { max($0 - (text.height - (text[explicit: .lastTextBaseline] ?? 0)), 0) } ?? 0
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first?.dimensions(in: ProposedViewSize(width: proposal.width, height: nil)) else { return .zero }
        let insets = insets(of: text)
        return CGSize(width: text.width, height: text.height + insets.top + insets.bottom)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let proposal = ProposedViewSize(width: bounds.width, height: nil)
        let insets = insets(of: subview.dimensions(in: proposal))
        subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY + insets.top), proposal: proposal)
    }
}
