// The change from the calendar to the field is ported from SwitchableDateEntryContent in Compose's
// DatePicker.kt.

import SwiftUI

/// The calendar or the field, and the one giving way to the other. `SwitchableDateEntryContent`, and
/// the `Crossfade` that `DateRangePicker` has in its place.
///
/// Only what is showing is there, but for the moment in which both are: a calendar behind the field
/// would be a hundred buttons for nothing, and a field behind the calendar would take the keyboard.
struct DatePickerModeSwitch<Calendar: View, Input: View>: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let mode: ExpressiveDatePickerMode
    /// The field slides up over a calendar that makes way, and the picker shrinks to it. False only fades
    /// the one into the other, in the room the larger of the two takes.
    let slides: Bool
    @ViewBuilder let calendar: Calendar
    @ViewBuilder let input: Input

    @State private var showsCalendar: Bool
    @State private var showsInput: Bool
    /// 0 is the calendar and 1 the field. Two of them, because what comes in and what goes out do so at
    /// different speeds.
    @State private var progress: CGFloat
    @State private var calendarOpacity: Double
    @State private var inputOpacity: Double
    @State private var leaving = 0

    init(
        mode: ExpressiveDatePickerMode, slides: Bool,
        @ViewBuilder calendar: () -> Calendar, @ViewBuilder input: () -> Input
    ) {
        self.mode = mode
        self.slides = slides
        self.calendar = calendar()
        self.input = input()
        let isInput = mode == .input
        _showsCalendar = State(initialValue: !isInput)
        _showsInput = State(initialValue: isInput)
        _progress = State(initialValue: isInput ? 1 : 0)
        _calendarOpacity = State(initialValue: isInput ? 0 : 1)
        _inputOpacity = State(initialValue: isInput ? 1 : 0)
    }

    var body: some View {
        DatePickerModeLayout(progress: progress, slides: slides, moves: !reduceMotion) {
            // In a stack each, which is there before what is in it is, and so has something to fade from.
            ZStack(alignment: .top) {
                if showsCalendar { calendar.transition(.identity) }
            }
            .opacity(calendarOpacity)
            .allowsHitTesting(mode == .calendar)

            ZStack(alignment: .top) {
                if showsInput { input.transition(.identity) }
            }
            .opacity(inputOpacity)
            .allowsHitTesting(mode == .input)
        }
        .clipped()
        .onChange(of: mode, perform: change)
    }

    private func change(to mode: ExpressiveDatePickerMode) {
        let isInput = mode == .input
        withTransaction(Transaction(animation: nil)) {
            showsCalendar = true
            showsInput = true
        }
        withAnimation(motion.defaultSpatial) { progress = isInput ? 1 : 0 }
        // Compose fades the range picker's two at one speed, and the other's coming in slower than going.
        withAnimation(slides && isInput ? motion.defaultEffects : motion.fastEffects) { inputOpacity = isInput ? 1 : 0 }
        withAnimation(slides && !isInput ? motion.defaultEffects : motion.fastEffects) { calendarOpacity = isInput ? 0 : 1 }

        leaving += 1
        let change = leaving
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: slides ? 700_000_000 : 250_000_000)
            // Unless it has been changed back in the meantime.
            guard change == leaving else { return }
            withTransaction(Transaction(animation: nil)) {
                showsCalendar = !isInput
                showsInput = isInput
            }
        }
    }
}

/// The calendar first and the field second, somewhere between the one and the other.
private struct DatePickerModeLayout: Layout {
    var progress: CGFloat
    let slides: Bool
    /// False where the reader has asked for less motion. The two still fade, and the size still changes.
    let moves: Bool

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(proposal) }
        guard sizes.count == 2 else { return .zero }
        let width = max(sizes[0].width, sizes[1].width)
        guard slides else { return CGSize(width: width, height: max(sizes[0].height, sizes[1].height)) }
        return CGSize(width: width, height: max(height(of: sizes), 0))
    }

    private func height(of sizes: [CGSize]) -> CGFloat {
        // One of them is empty but for the moment in which it matters.
        if sizes[0].height == 0 { return sizes[1].height }
        if sizes[1].height == 0 { return sizes[0].height }
        return sizes[0].height + (sizes[1].height - sizes[0].height) * progress
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let offsets: [CGFloat]
        if slides && moves {
            let input = subviews[1].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
            offsets = [-DatePickerMetrics.modeOffset * progress, input * (1 - progress)]
        } else {
            offsets = [0, 0]
        }
        for (subview, offset) in zip(subviews, offsets) {
            subview.place(
                at: CGPoint(x: bounds.minX, y: bounds.minY + offset),
                proposal: ProposedViewSize(width: bounds.width, height: slides ? nil : bounds.height)
            )
        }
    }
}
