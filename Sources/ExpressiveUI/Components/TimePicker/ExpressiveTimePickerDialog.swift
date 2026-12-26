import SwiftUI

// Ported from Compose Material3's `TimePickerDialog.kt`.

/// How a time is entered. Compose's `TimePickerDisplayMode`.
public enum ExpressiveTimePickerMode: CaseIterable, Sendable {
    /// ``ExpressiveTimePicker``. `TimePickerDisplayMode.Picker`.
    case clock
    /// ``ExpressiveTimeInput``.
    case input
    /// ``ExpressiveTimeScroll``.
    case scroll
}

public extension View {
    /// Asks for a time over the screen: a time picker in a dialog, with a button to take the time and one
    /// to leave it.
    ///
    /// ```swift
    /// .expressiveTimePickerDialog(isPresented: $isChoosing, selection: $alarm)
    /// ```
    ///
    /// The time changes only when it is confirmed, which cannot be done while something is typed that is
    /// no time. For other buttons, or a time that is not a `Date`, use the modifier with a `content` and
    /// `actions`.
    ///
    /// - Parameters:
    ///   - selection: What the picker opens with, and where the chosen time goes. It stays on its day.
    ///   - is24Hour: Whether there are 24 hours on the clock. Nil for what the environment's locale says.
    ///   - mode: What the picker begins as. The button at the leading end changes between this and typing,
    ///     or between typing and the clock if that is what it begins with.
    ///   - variant: Material's dialog, or Expressive's, which has no title.
    ///   - showsModeToggle: That button.
    ///   - dismissal: What sends the dialog away without a button.
    func expressiveTimePickerDialog(
        isPresented: Binding<Bool>,
        selection: Binding<Date>,
        is24Hour: Bool? = nil,
        mode: ExpressiveTimePickerMode = .clock,
        variant: ExpressiveTimePickerVariant = .standard,
        showsModeToggle: Bool = true,
        fieldShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings(),
        shape: ExpressiveCornerShape? = nil,
        dismissal: ExpressiveDialogDismissal = .all,
        confirmTitle: LocalizedStringKey = "OK",
        cancelTitle: LocalizedStringKey = "Cancel",
        paneTitle: LocalizedStringKey = "Time picker"
    ) -> some View {
        expressiveDialogWindow(
            isPresented: isPresented, width: TimePickerDialogLayout.width, dismissal: dismissal, paneTitle: paneTitle
        ) {
            TimePickerDialogDraftReader(
                selection: selection, is24Hour: is24Hour, mode: mode, showsModeToggle: showsModeToggle,
                options: TimePickerOptions(variant: variant, fieldShape: fieldShape, colors: colors, strings: strings),
                shape: shape, confirmTitle: confirmTitle, cancelTitle: cancelTitle,
                close: { isPresented.wrappedValue = false }
            )
        }
    }

    /// Puts a time picker of any kind over the screen, with buttons under it. Compose's
    /// `TimePickerDialog`, and its `VibrantTimePickerDialog`.
    ///
    /// ```swift
    /// @StateObject private var time = ExpressiveTimePickerState(hour: 7, minute: 30)
    /// @State private var mode = ExpressiveTimePickerMode.clock
    ///
    /// .expressiveTimePickerDialog(isPresented: $isChoosing) {
    ///     if mode == .clock { ExpressiveTimePicker(state: time) } else { ExpressiveTimeInput(state: time) }
    /// } title: {
    ///     Text(mode == .clock ? "Wake me at" : "Type a time")
    /// } modeToggle: {
    ///     ExpressiveTimePickerModeButton(mode: $mode)
    /// } actions: {
    ///     Button("OK") { alarm.set(hour: time.hour, minute: time.minute) }
    ///         .disabled(!time.isInputValid)
    ///     Button("Cancel") {}
    /// }
    /// ```
    ///
    /// The dialog is as wide as the picker, and as high as the window where the time is beside the dial.
    /// The confirming button comes first, and each closes the dialog after it has done what it does.
    ///
    /// - Parameters:
    ///   - variant: The colour of the dialog and the room around what is in it. Give the picker the same.
    ///   - color: What it is drawn on. Nil for `surfaceContainerHigh`, or `surfaceContainer` where it is
    ///     vibrant.
    ///   - onDismissRequest: A tap outside or an Escape, in place of closing the dialog.
    ///   - title: Over the picker, in `labelMedium`. Compose's vibrant dialog has none.
    ///   - modeToggle: At the leading end of the buttons.
    func expressiveTimePickerDialog<Content: View, Title: View, ModeToggle: View, Actions: View>(
        isPresented: Binding<Bool>,
        variant: ExpressiveTimePickerVariant = .standard,
        color: Color? = nil,
        shape: ExpressiveCornerShape? = nil,
        dismissal: ExpressiveDialogDismissal = .all,
        paneTitle: LocalizedStringKey = "Time picker",
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder title: () -> Title = { EmptyView() },
        @ViewBuilder modeToggle: () -> ModeToggle = { EmptyView() },
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        let dialog = TimePickerDialogContent(
            variant: variant, color: color, shape: shape, content: content(), title: title(), modeToggle: modeToggle(),
            actions: actions(), close: { isPresented.wrappedValue = false }
        )
        return expressiveDialogWindow(
            isPresented: isPresented, width: TimePickerDialogLayout.width, dismissal: dismissal, paneTitle: paneTitle,
            onDismissRequest: onDismissRequest
        ) {
            dialog
        }
    }
}

/// The button that changes a time picker from one way of entering the time to typing it, and back.
/// Compose's `TimePickerDialogDefaults.DisplayModeToggle` and `ScrollDisplayModeToggle`.
public struct ExpressiveTimePickerModeButton: View {
    @Environment(\.expressiveColors) private var scheme

    private let mode: Binding<ExpressiveTimePickerMode>
    private let picker: ExpressiveTimePickerMode
    private let strings: ExpressiveTimePickerStrings

    /// - Parameters:
    ///   - mode: What is showing.
    ///   - picker: What there is besides typing: the clock or the wheels.
    ///   - strings: What the button says when it is held, and to VoiceOver.
    public init(
        mode: Binding<ExpressiveTimePickerMode>,
        picker: ExpressiveTimePickerMode = .clock,
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        self.mode = mode
        self.picker = picker == .scroll ? .scroll : .clock
        self.strings = strings
    }

    public var body: some View {
        let isTyping = mode.wrappedValue == .input
        let name = Text(isTyping ? (picker == .scroll ? strings.switchToScroll : strings.switchToClock) : strings.switchToInput)
        Button(changingLabel: { mode.wrappedValue = isTyping ? picker : .input }) {
            Label { name } icon: {
                Image(systemName: isTyping ? (picker == .scroll ? "arrow.up.and.down" : "clock.fill") : "keyboard.fill")
            }
        }
        .buttonStyle(.expressiveIcon(.standard, colors: ExpressiveButtonColors(content: scheme.onSurfaceVariant)))
        .expressiveTooltip(name)
    }
}

// MARK: - The time being thought about

/// Reads the environment that says what time a date is.
struct TimePickerDialogDraftReader: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @Environment(\.locale) private var locale

    let selection: Binding<Date>
    let is24Hour: Bool?
    let mode: ExpressiveTimePickerMode
    let showsModeToggle: Bool
    let options: TimePickerOptions
    let shape: ExpressiveCornerShape?
    let confirmTitle: LocalizedStringKey
    let cancelTitle: LocalizedStringKey
    let close: () -> Void

    var body: some View {
        let calendar = calendar.timePickerCalendar(in: timeZone)
        let time = TimePickerTime(selection.wrappedValue, in: calendar)
        TimePickerDialogDraft(
            state: ExpressiveTimePickerState(
                hour: time.hour, minute: time.minute, is24Hour: is24Hour ?? locale.timePickerHas24Hours
            ),
            mode: mode, showsModeToggle: showsModeToggle, options: options, shape: shape,
            confirmTitle: confirmTitle, cancelTitle: cancelTitle, close: close
        ) {
            selection.wrappedValue = $0.date(on: selection.wrappedValue, in: calendar)
        }
    }
}

/// The time while the dialog is open, which is only the app's once it has been confirmed.
private struct TimePickerDialogDraft: View {
    @StateObject private var state: ExpressiveTimePickerState
    @State private var mode: ExpressiveTimePickerMode

    private let picker: ExpressiveTimePickerMode
    private let showsModeToggle: Bool
    private let options: TimePickerOptions
    private let shape: ExpressiveCornerShape?
    private let confirmTitle: LocalizedStringKey
    private let cancelTitle: LocalizedStringKey
    private let close: () -> Void
    private let confirm: (TimePickerTime) -> Void

    init(
        state: @autoclosure @escaping () -> ExpressiveTimePickerState, mode: ExpressiveTimePickerMode,
        showsModeToggle: Bool, options: TimePickerOptions, shape: ExpressiveCornerShape?,
        confirmTitle: LocalizedStringKey, cancelTitle: LocalizedStringKey, close: @escaping () -> Void,
        confirm: @escaping (TimePickerTime) -> Void
    ) {
        _state = StateObject(wrappedValue: state())
        _mode = State(initialValue: mode)
        picker = mode == .scroll ? .scroll : .clock
        self.showsModeToggle = showsModeToggle
        self.options = options
        self.shape = shape
        self.confirmTitle = confirmTitle
        self.cancelTitle = cancelTitle
        self.close = close
        self.confirm = confirm
    }

    var body: some View {
        TimePickerDialogContent(
            variant: options.variant, color: options.colors.container, shape: shape,
            content: picker(for: mode),
            title: options.variant == .standard ? Text(mode == .input ? options.strings.inputTitle : options.strings.title) : nil,
            modeToggle: Group {
                if showsModeToggle {
                    ExpressiveTimePickerModeButton(mode: $mode, picker: picker, strings: options.strings)
                }
            },
            actions: Group {
                Button(confirmTitle) { confirm(TimePickerTime(hour: state.hour, minute: state.minute)) }
                    .disabled(!state.isInputValid)
                Button(cancelTitle) {}
            },
            close: close
        )
    }

    @ViewBuilder
    private func picker(for mode: ExpressiveTimePickerMode) -> some View {
        switch mode {
        case .clock:
            ExpressiveTimePicker(
                state: state, variant: options.variant, fieldShape: options.fieldShape, colors: options.colors,
                strings: options.strings
            )
        case .input:
            ExpressiveTimeInput(
                state: state, variant: options.variant, fieldShape: options.fieldShape, colors: options.colors,
                strings: options.strings
            )
        case .scroll:
            ExpressiveTimeScroll(state: state, colors: options.colors, strings: options.strings)
        }
    }
}

// MARK: - The dialog

/// The picker with its title and its buttons, without the window.
struct TimePickerDialogContent<Content: View, Title: View, ModeToggle: View, Actions: View>: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveDialogSpace) private var space

    let variant: ExpressiveTimePickerVariant
    var color: Color?
    var shape: ExpressiveCornerShape?
    let content: Content
    let title: Title
    let modeToggle: ModeToggle
    let actions: Actions
    var close: () -> Void = {}

    var body: some View {
        ExpressiveDialogContainer(
            color: color ?? (variant == .standard ? scheme.surfaceContainerHigh : scheme.surfaceContainer), shape: shape
        ) {
            TimePickerDialogLayout(variant: variant, space: space) {
                // In a stack each, so that there are three of them whatever they are given.
                ZStack(alignment: .topLeading) {
                    title
                        .expressiveSlotTextStyle(\.labelMedium)
                        .foregroundStyle(scheme.onSurface)
                        .accessibilityAddTraits(.isHeader)
                }
                ZStack(alignment: .topLeading) { content }
                    .environment(\.timePickerLayout, layout)
                HStack(alignment: .top, spacing: 8) {
                    modeToggle
                    Spacer(minLength: 0)
                    ExpressiveDialogButtons { ExpressiveDismissingButtons(dismiss: close) { actions } }
                        // `DialogTokens.ActionLabelTextColor`.
                        .expressiveContentColor(scheme.primary)
                }
            }
        }
    }

    /// Beside the dial only where the window is too low for it to be under the time.
    private var layout: ExpressiveTimePicker.Layout? {
        space.map { TimePickerDialogLayout.pickerLayout(in: $0) }
    }
}

/// The title, the picker and the buttons. `TimePickerCustomLayout` and `VibrantTimePickerCustomLayout`.
struct TimePickerDialogLayout: Layout {
    /// As wide as what is in it. `usePlatformDefaultWidth = false`.
    static let width = ExpressiveDialogWidth(min: 0, max: .infinity, followsPlatform: false)

    /// The dialog around a clock with the time over it, which is the highest there is.
    static let verticalClockHeight: CGFloat = 528

    static func pickerLayout(in space: CGSize) -> ExpressiveTimePicker.Layout {
        space.height < space.width && space.height < verticalClockHeight ? .horizontal : .vertical
    }

    let variant: ExpressiveTimePickerVariant
    /// The space the dialog is in, for one that takes all of the height.
    var space: CGSize?

    struct Frames: Equatable {
        var size: CGSize
        var title: CGPoint
        var content: CGPoint
        var actions: CGPoint
    }

    /// - Parameters:
    ///   - height: What there is, or what the dialog has been given.
    ///   - layout: How a clock is laid out in this window.
    static func frames(
        title: CGSize, content: CGSize, actions: CGSize, height: CGFloat?, variant: ExpressiveTimePickerVariant,
        layout: ExpressiveTimePicker.Layout
    ) -> Frames {
        // No title takes no room, and neither does what is under it.
        let titleHeight = title.height > 0 ? title.height + 20 : 0
        // Fields and wheels are wider than they are high as well, and are laid out as on a phone held
        // upright all the same. 200 is the smallest dial. Compose goes by that alone, and with the largest
        // text the words under a wrong hour are high enough to be taken for one.
        let isLandscape = layout == .horizontal && content.width > content.height && content.height >= 200
        let isVibrant = variant == .vibrant
        let side: CGFloat = isVibrant && !isLandscape ? 12 : 24
        let width = content.width + 2 * side

        guard isLandscape else {
            let top: CGFloat = isVibrant ? 12 : 24
            let gap: CGFloat = isVibrant ? 12 : 0
            let needed = 2 * top + titleHeight + content.height + gap + actions.height
            // Over a keyboard on a phone on its side the margins are what there is to give.
            let squeeze = min(max(needed - (height ?? needed), 0) / 2, top - 4)
            let contentY = top - squeeze + titleHeight
            return Frames(
                size: CGSize(width: width, height: needed - 2 * squeeze),
                title: CGPoint(x: 24, y: top - squeeze),
                content: CGPoint(x: side, y: contentY),
                actions: CGPoint(x: side, y: contentY + content.height + gap)
            )
        }

        let (top, gap, bottom): (CGFloat, CGFloat, CGFloat) = isVibrant ? (12, 24, 12) : (16, 4, 8)
        let needed = top + content.height + gap + actions.height + bottom
        let height = height ?? needed
        let rest = height - needed
        let contentY = top + rest / 2
        var actionsY = contentY + content.height + gap
        if !isVibrant { actionsY += rest / 2 - (height >= 384 ? 16 : 0) }
        return Frames(
            size: CGSize(width: width, height: height),
            title: CGPoint(x: 24, y: 24),
            content: CGPoint(x: side, y: contentY),
            actions: CGPoint(x: side, y: actionsY)
        )
    }

    private struct Measured {
        var frames: Frames
        var title, content, actions: CGSize
    }

    private func measure(_ subviews: Subviews, height: CGFloat?) -> Measured? {
        guard subviews.count == 3 else { return nil }
        let height = height.flatMap { $0.isFinite ? $0 : nil }
        let content = subviews[1].sizeThatFits(ProposedViewSize(width: nil, height: height))
        let inside = ProposedViewSize(width: content.width, height: nil)
        let title = subviews[0].sizeThatFits(inside)
        let actions = subviews[2].sizeThatFits(inside)
        return Measured(
            frames: Self.frames(
                title: title, content: content, actions: actions, height: height, variant: variant,
                layout: space.map(Self.pickerLayout) ?? .horizontal
            ),
            title: title, content: content, actions: CGSize(width: content.width, height: actions.height)
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        measure(subviews, height: proposal.height ?? space?.height)?.frames.size ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let measured = measure(subviews, height: space?.height ?? bounds.height) else { return }
        func place(_ index: Int, at point: CGPoint, _ size: CGSize) {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: ProposedViewSize(size)
            )
        }
        place(0, at: measured.frames.title, measured.title)
        place(1, at: measured.frames.content, measured.content)
        place(2, at: measured.frames.actions, measured.actions)
    }
}
