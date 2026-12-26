# Date picker

A calendar to choose a day from, with a field to type the date in instead, and a second picker for a
range of days.

![A date picker in a dialog, light and dark](Images/date-picker-overview.png)

```swift
@State private var date: Date?

Button("Departure") { isChoosing = true }
    .expressiveDatePickerDialog(isPresented: $isChoosing, selection: $date)
```

The date changes when OK is pressed, which cannot be done while there is none.

There are three parts, and they can be used by themselves:

| Name | For |
| --- | --- |
| `ExpressiveDatePicker` | One date, on a page or in a dialog |
| `ExpressiveDateRangePicker` | A first day and a last, on a sheet or a full screen |
| `expressiveDatePickerDialog` | Either of them over the page, with buttons |

## The date you get

The first moment of the chosen day, in the time zone the picker was given. That is the reader's own
unless you say otherwise, so `Text(date, style: .date)` shows the day that was tapped. A date you set
counts as the day it falls on there, whatever its hour.

Compose hands over midnights in Greenwich instead. Shown in the reader's time zone, those are the evening
before everywhere west of it. For the same numbers pass `timeZone: .gmt`, and format them with it too.

The calendar is Gregorian in every language, as in Compose. The first day of the week, the names, the
digits and the order in which a date is typed are those of the environment's `locale`.

## Which dates

```swift
ExpressiveDatePicker(
    selection: $date,
    yearRange: 2026...2027,
    selectableDates: ExpressiveSelectableDates { $0 >= Calendar.current.startOfDay(for: .now) }
)
```

The closure gets the same first moments that you do. It is asked for every day of a month on show, so
keep it quick. `ExpressiveSelectableDates(date:year:)` rules whole years out, which then cannot be chosen
among the years either. Without a `yearRange` there are the years from 1900 to 2100.

## Watching the month

For more than the date, hold on to a state. It has the `selection`, the `displayedMonth`, the
`displayMode` and the `selectableDates`, all of which can be changed while the picker is on screen:

```swift
@StateObject private var state = ExpressiveDatePickerState(displayMode: .input)

ExpressiveDatePicker(state: state)
Button("Today") {
    state.selection = .now
    state.displayedMonth = .now
}
```

A new selection does not turn the calendar to its month. Changing the mode does.

## The years

![The years of a date picker, light and dark](Images/date-picker-years.png)

The month over the calendar is a button. It opens the years, and choosing one shows the same month of
that year.

## A range

![A date range picker, light and dark](Images/date-picker-range.png)

```swift
ExpressiveDateRangePicker(start: $arrival, end: $departure)
```

The first tap begins a range and the second ends it. A tap on a day before the first begins another, and
so does a tap when the range is complete. The same day twice is a range of one day.

It fills whatever height it is given and scrolls by itself, so it goes on a sheet or a screen of its
own and not into a scroll view. The room over the headline is for your close button and your Save.

In a dialog:

```swift
.expressiveDatePickerDialog(isPresented: $isChoosing) {
    ExpressiveDateRangePicker(state: state)
} actions: {
    Button("OK") { book(from: state.start, to: state.end) }
        .disabled(state.end == nil)
    Button("Cancel") {}
}
```

As in the other dialogs, the confirming button comes first and pressing one closes the dialog.

## Typing

The field shows the order of the language, such as `DD.MM.YYYY`, and puts in what stands between the parts
itself. Only digits are taken, so a date can also be pasted as it is. Something is wrong only once all eight
digits are there. The field then says what: that there is no such date, that it is outside the years,
that it cannot be chosen, or that a range ends before it begins. Until it is right there is no selection.

The field takes the keyboard when it appears. `focusesInput: false` leaves that to the reader.

## Changing it

`showsModeToggle: false` takes away the button that changes between the calendar and the field.

`title` and `headline` are slots with their place, style and colour. `ExpressiveDatePickerTitle` and
`ExpressiveDatePickerHeadline` are what is there otherwise, for adding to them. An empty slot is left
out:

```swift
ExpressiveDatePicker(selection: $date, showsModeToggle: false, title: {}, headline: {})
```

`ExpressiveDatePickerFormatter` changes how dates are written, with the skeletons of Unicode's date
patterns: `yMMMEd` is "Sat, Aug 15, 2026". `ExpressiveDatePickerStrings` has every other word.

## Geometry

| Token | Value |
| --- | --- |
| `ContainerWidth` | 360, in a dialog and where no width is offered |
| `ContainerHeight` | 568, the height of the dialog |
| `HeaderContainerHeight` | 120, with the line under it |
| `MonthYearHeight` | 56, the row with the month and the arrows |
| `RecommendedSizeForAccessibility` | 48, a day and its row |
| `DateContainerWidth` | 40, the circle |
| `DateTodayContainerOutlineWidth` | 1 |
| `SelectionYearContainerWidth` / `Height` | 72 / 36, three to a row, 16 between the rows |
| `DatePickerHorizontalPadding` | 12 |
| `InputTextFieldPadding` | 24 at the sides, 10 over it |

A month always has the room of six weeks, so nothing under it moves when it turns. The days are spread
evenly over the width. A band behind a range is 40 high and runs from the middle of the first day to
the middle of the last, and to the edges of every week in between.

## Colour

| Part | Role |
| --- | --- |
| Container | `surfaceContainerHigh` |
| Title, headline, month, arrows | `onSurfaceVariant` |
| Initials of the weekdays, days | `onSurface` |
| Selected day or year | `onPrimary` on `primary` |
| Today, this year | `primary`, with a line round it |
| Days in a range | `onSecondaryContainer` on `secondaryContainer` |
| Years | `onSurfaceVariant` |
| Line under the header | `outlineVariant` |

What cannot be chosen is at 38%, its circle too. `ExpressiveDatePickerColors` changes any of them. Its
`textField` is for the field, whose colours are those of an outlined [text field](TextField.md).

There is no shadow: Compose gives the dialog a tonal elevation of 0 and no other.

## Motion

| Change | Motion |
| --- | --- |
| A swipe | Follows the finger. A flick goes to the next month, a slow drag to the nearest, on `defaultEffectsSpec` |
| The arrows | A spring of damping 1 and stiffness 1500 |
| A day or a year chosen | The circle is there at once, the number changes colour on `defaultEffectsSpec` |
| The years | Come down from under the row of buttons on `defaultEffectsSpec`, fading in from 60%, and fade out on `fastEffectsSpec` |
| Calendar to field | The field comes up from below on `defaultSpatialSpec`, the calendar goes up by 48 and fades, and the picker shrinks between them |
| The same for a range | One fades into the other |

With Reduce Motion on, the years and the two modes only fade.

## Accessibility

A day is read as its whole date, "Today, Saturday, August 15, 2026", and as selected when it is. In a range
"Start date", "End date" or "In range" comes before that. The headline is read with "Current selection",
and it and the month are announced when they change. The arrows and the button for the mode say what they
do, to VoiceOver and in a tooltip.

In a range picker each month is a heading with two actions, to scroll to the month before and to the
one after.

With a keyboard, left and right go from day to day and on into the next month, and up and down by a week.
That needs iOS 17 or macOS 14.

The circles keep their size with large text, as on Android, so the text in a calendar stops growing at
the first of the accessibility sizes. The headline and the field go on, except that in a dialog the
headline and the buttons stop there too, for all six weeks to fit between them.

## Different from Android

- Dates are in the reader's time zone, as above.
- The headline is written in the language of the picker. Android writes it in that of the phone, even in
  a picker with another.
- Setting the selection to nil empties the field. Android leaves what was typed.
- In a range, the two fields are looked at together. Android forgets the last day while the first is being
  corrected, although it is still in its field.
- Where there is less than 336 for the seven days, on a small phone with margins, they move closer
  together. Android cuts the last one off.
- The digits come up on a number pad, which has no key on iPhone to put it away with. It goes when the
  dialog is closed or the calendar comes back.
- The icons are SF Symbols.
