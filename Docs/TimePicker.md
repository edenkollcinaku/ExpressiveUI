# Time picker

Material 3's time pickers. There are three ways of entering a time, and a dialog to do it in.

![The clock picker, light and dark](Images/time-picker-overview.png)

```swift
@State private var alarm = Date()

ExpressiveTimePicker(selection: $alarm)
```

| View | For |
| --- | --- |
| `ExpressiveTimePicker` | Choosing on a clock, the hour and then the minute |
| `ExpressiveTimeInput` | Typing |
| `ExpressiveTimeScroll` | Two wheels, one for each |

All three draw nothing behind themselves, and take the same arguments.

## The time

Bind a `Date`, which keeps its day, or an hour and a minute:

```swift
ExpressiveTimePicker(selection: $meeting.start)
ExpressiveTimePicker(hour: $hour, minute: $minute)
```

The environment's calendar and time zone say what time a date is. Its locale says whether the clock has 12
hours or 24, and on a device that includes the reader's own setting. `is24Hour:` overrides it.

For more than that, keep the state yourself:

```swift
@StateObject private var time = ExpressiveTimePickerState(hour: 7, minute: 30)

ExpressiveTimePicker(state: time)
```

`hour` runs from 0 to 23 on either clock. `selection` is the half that is being chosen. Several pickers can
share a state, so a clock can become a pair of fields without the time being lost.

## The clock

![Twelve hours, 24 hours with the hand on the inner ring, and minutes](Images/time-picker-faces.png)

Tap a number or drag the hand. A tap on the minutes goes to the nearest five, and a drag to any minute there
is. With 24 hours the afternoon is on a ring of its own, inside the morning's.

Choosing an hour goes on to the minutes: once the hand has arrived after a tap, or as soon as the finger
lifts after a drag. The boxes over the dial go back and forth.

`layout: .horizontal` puts the time beside the dial. That is what you get anyway on a phone on its side.

![The time beside the dial](Images/time-picker-horizontal.png)

## Typing

![The fields for the hour and the minute, light and dark](Images/time-input-overview.png)

```swift
ExpressiveTimeInput(state: time)
```

The fields take the keyboard as they appear, so do not put one on a page that is about something else. A
third digit starts the field again, so there is nothing to delete first. The keyboard goes on to the minute
once the hour cannot be another: after 2 to 9 on a 12-hour clock, and otherwise after two digits.

A number that is no hour or no minute turns its field red and says which are. `hour` and `minute` keep the
last time that was one. Ask before you go on:

```swift
Button("Save") { store.save(time.hour, time.minute) }
    .disabled(!time.isInputValid)
```

What has been typed is in `hourInput` and `minuteInput`. A field of your own sets those, and they become the
time if they are one.

## Scrolling

![Two wheels and AM and PM, light and dark](Images/time-scroll-overview.png)

```swift
ExpressiveTimeScroll(selection: $alarm)
```

These are two [scroll fields](ScrollField.md). There is no standard one: Compose draws them with vibrant
colours and sizes only.

## Vibrant

![The vibrant clock picker, light and dark](Images/time-picker-vibrant.png)

```swift
ExpressiveTimePicker(state: time, variant: .vibrant)
```

This is Expressive's. Its boxes are larger and rounder, its parts are the lightest surface there is, and a
border shows which half is being chosen. It needs something darker than the page under it, such as
`surfaceContainer`.

Fields or wheels that stand on a page can have a button of yours beside them. They are a little higher
then, and AM and PM are smaller:

```swift
ExpressiveTimeScroll(state: time) {
    ExpressiveTimePickerModeButton(mode: $mode, picker: .scroll)
}
```

## In a dialog

![The dialog with a clock, and the vibrant one with wheels](Images/time-picker-dialog.png)

```swift
.expressiveTimePickerDialog(isPresented: $isChoosing, selection: $alarm)
```

The date changes when OK is pressed, and not before. The button at the leading end changes to typing and
back. `mode: .scroll` starts with the wheels, and `variant: .vibrant` is Expressive's dialog, which has no
title.

For other buttons, or a time that is not a date, write it out:

```swift
.expressiveTimePickerDialog(isPresented: $isChoosing) {
    switch mode {
    case .clock: ExpressiveTimePicker(state: time)
    case .input: ExpressiveTimeInput(state: time)
    case .scroll: ExpressiveTimeScroll(state: time)
    }
} title: {
    Text(mode == .input ? "Type a time" : "Wake me at")
} modeToggle: {
    ExpressiveTimePickerModeButton(mode: $mode)
} actions: {
    Button("Set") { store.setAlarm(hour: time.hour, minute: time.minute) }
        .disabled(!time.isInputValid)
    Button("Cancel") {}
}
```

The confirming button comes first, and both close the dialog, as in [an alert](Dialog.md). Give a vibrant
dialog a vibrant picker. In a window too low for the clock to be under the time, the two are side by side
and the dialog takes all of the height.

## Geometry

| What | Standard | Vibrant | From |
| --- | --- | --- | --- |
| Box for the hour or minute | 96 x 80 | 100 x 120, and 132 wide with 24 hours | `TimeSelectorContainerWidth`, `VibrantTimeFieldWidth` |
| Field | 96 x 72 | 100 x 120, or 136 high with a button beside it | `TimeFieldContainerWidth`, `UncontainedTimeFieldHeight` |
| Their corners | `small`, 8 | `large`, 16 | `TimeSelectorContainerShape`, `TimePickerShapes` |
| Digits | `displayLarge`; `displayMedium` in a field | `displayLarge` | `TimeSelectorLabelTextFont`, `TimeFieldLabelTextFont` |
| Colon | 24 | 16 | `DisplaySeparatorWidth` |
| AM and PM, beside the time | 52 x 80, or 72 by a field, 4 apart | 56 x 120, 8 apart | `PeriodSelectorVerticalContainerWidth` |
| AM and PM, under the time | 216 x 38, 4 apart | 216 x 40, 16 apart | `PeriodSelectorHorizontalContainerWidth` |
| Time to dial | 36 | 12, or 52 side by side | `ClockDisplayBottomMargin` |
| Dial | 256 | 256 | `ClockDialContainerSize` |
| Dial beside the time | 256, 238 or 200 as the height allows | 256 | `ClockFaceSizeModifier` |

| On the dial | Value | From |
| --- | --- | --- |
| Numbers from the middle | 101, and 69 on the inner ring | `OuterCircleToSizeRatio`, `InnerCircleToSizeRatio` |
| Between the rings | 74 from the middle | `MaxDistance` |
| End of the hand | 48 | `ClockDialSelectorHandleContainerSize` |
| Hand | 2 | `ClockDialSelectorTrackContainerWidth` |
| Middle | 8 | `ClockDialSelectorCenterContainerSize` |

| Dialog | Standard | Vibrant |
| --- | --- | --- |
| Room at the sides | 24 | 12, or 24 on a phone on its side |
| Room over and under | 24 | 12 |
| Title | `labelMedium`, with 20 under it | none |
| Picker to buttons | 0 | 12 |
| Corners | `extraLarge`, 28 | the same |

## Colour

| Part | Standard | Vibrant |
| --- | --- | --- |
| Dialog | `surfaceContainerHigh` | `surfaceContainer` |
| Dial | `surfaceContainerHighest` | `surfaceContainerLowest` |
| Numbers | `onSurface` | the same |
| Number under the hand | `onPrimary` | the same |
| Hand | `primary` | the same |
| Box being chosen | `onPrimaryContainer` on `primaryContainer` | `primary` on `surfaceContainerLowest`, with a `primary` border |
| The other box | `onSurface` on `surfaceContainerHighest` | `onSurface` on `surfaceContainerLowest` |
| AM or PM, chosen | `onPrimaryContainer` on `primaryContainer` | the same |
| The other | `onSurfaceVariant` on `surfaceContainerLowest` | the same |
| Border of a field with the keyboard | `outline` | `primary` |
| Field with no time in it | `error` on `errorContainer` | the same |

Change any of them with `colors: ExpressiveTimePickerColors(…)`. A number the hand half covers is in two
colours, cut where the hand ends.

`.disabled(true)` is Material's usual 38% for content and 10% for surfaces.

## Motion

| What moves | Spring |
| --- | --- |
| The hand | the motion scheme's `defaultSpatial` |
| Hours to minutes, cross-faded | `defaultEffects` |
| The shape of AM and PM | `fastSpatial` |

The hand takes the shorter way round, and swings a little past. It is under the finger during a drag, and
on a number between two hours only until you let go. With Reduce Motion it is there at once.

An hour that was tapped goes on to the minutes a tenth of a second after the hand has arrived.

## Accessibility

- Every number on the dial is a button: "5 o'clock", "17 hours" or "25 minutes". They are read clockwise
  from the top.
- With VoiceOver or Switch Control on, choosing an hour does not go on to the minutes, and neither does
  typing one. Compose does the same for TalkBack.
- The boxes are buttons called "Select hour" and "Select minutes" with the time as their value, and AM and
  PM are a group.
- AM and PM can be tapped in at least 48pt each, though the smaller ones are drawn 38 high.
- With a keyboard, choosing a box with the space bar goes on to the dial, where the arrow keys go round the
  numbers and the space bar chooses one. That needs iOS 17 or macOS 14.
- A picker is as large at every text size, since it would soon be wider than a phone. The digits grow for as
  long as they fit.
- The words are in `ExpressiveTimePickerStrings`, and are looked up in your app's string catalogue. AM and PM
  are the locale's own.

The dial and the time run from left to right in every language. What is around them turns round.

## Different from Android

- A time you change yourself moves the hand. Compose's stays where it was until the next touch.
- The numbers that are fading out stay as they were. In Compose a 24-hour face loses its inner ring at once,
  and the 0 at its top turns into 12.
- Wheels have the hour on the left in every language, as the clock and the fields do. Compose turns them
  round, so that half past ten reads 30:10 in Arabic. Its dialog leaves the title on the left there.
- A field that was left empty says the time again once you come back to it.
- The box of an hour that is out of range shows what was typed. Compose shows 27 for 15 in the afternoon.
- A digit that would be the third is taken from wherever it was typed. A paste of three or more digits is
  refused, with a tap to feel, as on Android.
- A tablet or a Mac has the time over the dial, since there is the height for it. Compose goes by whether
  the screen is wider than it is high.
- The iPhone's number pad has no key to be done with. Tap the other field, or a button.
- Compose has no disabled time picker.
