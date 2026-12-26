import SwiftUI

/// What a checkbox and a radio button share: a 20pt mark, the state layer around it, 48pt to hit it
/// in, and an optional label that is part of the same press.
///
/// The label is laid out as Google's `CheckboxWithTextSample` does it, 16pt after the touch target.
/// The row is one button, so a tap on the words lands on the mark and a screen reader stops once.
struct ExpressiveSelectionControl<Mark: View, RingShape: Shape, Label: View>: View {
    @Environment(\.expressiveContentColor) private var contentColor
    @Environment(\.isEnabled) private var isEnabled

    /// Nil draws the control without making it one: something around it is pressed instead.
    let action: (() -> Void)?
    /// What the inset focus ring follows. Compose gives the checkbox and the radio button their own.
    let ringShape: RingShape
    @ViewBuilder let mark: Mark
    @ViewBuilder let label: Label

    @State private var isHovered = false

    var body: some View {
        if let action {
            Button(action: action) {
                EmptyView()
            }
            .buttonStyle(ExpressivePressStyle { _, isPressed in
                row(box.modifier(StateLayer(ringShape: ringShape, isPressed: isPressed, isHovered: isHovered))
                    .expressiveInteractiveSize())
                    .contentShape(Rectangle())
                    .onHover { isHovered = $0 }
            })
        } else {
            row(box)
        }
    }

    /// `CheckboxDefaultPadding` and `RadioButtonPadding`, both 2.
    private var box: some View {
        mark
            .frame(width: ExpressiveSelectionMetrics.markSize, height: ExpressiveSelectionMetrics.markSize)
            .expressiveMovesAsOne()
            .padding(ExpressiveSelectionMetrics.markPadding)
    }

    private func row(_ box: some View) -> some View {
        HStack(spacing: 0) {
            box
            // The space above and below keeps a label that wraps apart from the next row's. One line has
            // more than this already.
            ExpressiveLabelInsets(
                EdgeInsets(top: 8, leading: ExpressiveSelectionMetrics.labelSpacing, bottom: 8, trailing: 0)
            ) {
                VStack(alignment: .leading, spacing: 0) { label }
                    .expressiveSlotTextStyle(\.bodyLarge)
                    .foregroundStyle(contentColor.opacity(isEnabled ? 1 : ExpressiveStateOpacity.disabledContent))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private struct StateLayer: ViewModifier {
        @Environment(\.expressiveContentColor) private var contentColor
        @Environment(\.isEnabled) private var isEnabled

        let ringShape: RingShape
        let isPressed: Bool
        let isHovered: Bool

        func body(content: Content) -> some View {
            content
                .expressiveStateLayer(
                    contentColor, radius: ExpressiveSelectionMetrics.stateLayerRadius,
                    isPressed: isPressed, isHovered: isHovered, isEnabled: isEnabled
                )
                .expressiveFocusRing(in: ringShape)
        }
    }
}

enum ExpressiveSelectionMetrics {
    static let markSize: CGFloat = 20
    static let markPadding: CGFloat = 2
    /// Half of `StateLayerSize`.
    static let stateLayerRadius: CGFloat = 20
    /// Both controls draw their outline this wide.
    static let strokeWidth: CGFloat = 2
    /// Between the control and its label in Google's samples.
    static let labelSpacing: CGFloat = 16
}

/// Space around a control's label, and none at all around an empty one, which leaves the control with
/// only what is drawn of it.
struct ExpressiveLabelInsets: Layout {
    private let insets: EdgeInsets

    init(_ insets: EdgeInsets) {
        self.insets = insets
    }

    private func isEmpty(_ subviews: Subviews) -> Bool {
        !subviews.contains { $0.sizeThatFits(.unspecified).width > 0 }
    }

    private func inner(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(
            width: proposal.width.map { max($0 - insets.leading - insets.trailing, 0) },
            height: proposal.height.map { max($0 - insets.top - insets.bottom, 0) }
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !isEmpty(subviews) else { return .zero }
        let label = subviews[0].sizeThatFits(inner(proposal))
        return CGSize(
            width: label.width + insets.leading + insets.trailing, height: label.height + insets.top + insets.bottom
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.minX + insets.leading, y: bounds.minY + insets.top),
            proposal: inner(ProposedViewSize(bounds.size))
        )
    }
}

/// A `Toggle` drawn with its label, or without it where `labelsHidden()` asks for that. A screen
/// reader is told the label either way.
///
/// A style can find out about `labelsHidden()` from iOS 18 and macOS 15 on. Before that the label is
/// always drawn.
struct ExpressiveLabelled<Label: View, Control: View>: View {
    let label: Label
    @ViewBuilder let control: (_ showsLabel: Bool) -> Control

    var body: some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            Reader(label: label, control: control)
        } else {
            control(true)
        }
    }

    @available(iOS 18.0, macOS 15.0, *)
    private struct Reader: View {
        @Environment(\.labelsVisibility) private var visibility

        let label: Label
        let control: (Bool) -> Control

        var body: some View {
            if visibility == .hidden {
                control(false).accessibilityLabel { _ in label }
            } else {
                control(true)
            }
        }
    }
}
