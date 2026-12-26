import SwiftUI

/// The lengths in Compose Material3's `TimePicker.kt`, `TimePickerTokens.kt` and `TimeInputTokens.kt`.
struct TimePickerMetrics: Equatable {
    /// A box with half of the time in it.
    var box: CGSize
    /// The room the colon has between them.
    var separatorWidth: CGFloat
    var textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle>

    /// AM over PM, beside the time.
    var toggle: CGSize
    var toggleGap: CGFloat
    var toggleSpacing: CGFloat

    /// The dial on its own or beside the time, or the time typed or scrolled.
    enum Kind { case clock, input }

    init(_ variant: ExpressiveTimePickerVariant, _ kind: Kind, isWide: Bool = false, hasAccessory: Bool = false) {
        switch (variant, kind) {
        case (.standard, .clock):
            // `TimeSelectorContainerWidth` and `…Height`, `DisplaySeparatorWidth`.
            box = CGSize(width: 96, height: 80)
            separatorWidth = 24
            textStyle = \.displayLarge
            // `PeriodSelectorVerticalContainerWidth` and `…Height`, `PeriodTogglePaddingSmall`.
            toggle = CGSize(width: 52, height: 80)
            toggleGap = 4
            toggleSpacing = 4
        case (.standard, .input):
            // `TimeFieldContainerWidth` and `…Height`, `PeriodSelectorContainerWidth` and `…Height`.
            box = CGSize(width: 96, height: 72)
            separatorWidth = 24
            textStyle = \.displayMedium
            toggle = CGSize(width: 52, height: 72)
            toggleGap = 4
            toggleSpacing = 4
        case (.vibrant, _):
            // `VibrantTimeFieldWidth` and `…WidthPortrait`, `UncontainedTimeFieldHeight`.
            box = CGSize(width: isWide ? 132 : 100, height: hasAccessory ? 136 : 120)
            separatorWidth = 16
            textStyle = \.displayLarge
            toggle = CGSize(width: 56, height: 120)
            toggleGap = 8
            toggleSpacing = kind == .clock ? 16 : 8
        }
    }

    // MARK: Around the dial

    /// AM beside PM, under the time. `PeriodSelectorHorizontalContainerWidth` and `…Height`.
    static func horizontalToggle(_ variant: ExpressiveTimePickerVariant) -> (size: CGSize, gap: CGFloat) {
        variant == .standard ? (CGSize(width: 216, height: 38), 4) : (CGSize(width: 216, height: 40), 16)
    }

    static let horizontalToggleSpacing: CGFloat = 16

    /// From the time to the dial. `ClockDisplayBottomMargin`, `VibrantVerticalTimePickerGap` and
    /// `VibrantHorizontalTimePickerGap`.
    static func dialSpacing(_ variant: ExpressiveTimePickerVariant, _ axis: Axis) -> CGFloat {
        guard variant == .vibrant else { return 36 }
        return axis == .vertical ? 12 : 52
    }

    /// Under the dial. `ClockFaceBottomMargin`.
    static func belowDial(_ variant: ExpressiveTimePickerVariant) -> CGFloat { variant == .standard ? 24 : 0 }

    /// How large the dial is beside the time, where there may not be the height for all of it.
    /// `ClockFaceSizeModifier`.
    static func dial(maxHeight: CGFloat?) -> CGFloat {
        guard let maxHeight else { return 256 }
        // A stack or a dialog measures the picker, and then offers it the height it asked for. That is
        // not less room than there was.
        if let own = [CGFloat(256), 238].first(where: { abs($0 - maxHeight) < 0.5 }) { return own }
        return maxHeight >= 384 ? 256 : maxHeight >= 330 ? 238 : 200
    }

    // MARK: The column beside the fields that has a button of the caller's in it

    /// `UncontainedToggleHeight`.
    static let sideColumnHeight: CGFloat = 140
    static let sideItemHeight: CGFloat = 40
    static let sideSpacing: CGFloat = 4

    // MARK: Typing

    /// `SupportLabelTop`.
    static let supportingSpacing: CGFloat = 7
}
