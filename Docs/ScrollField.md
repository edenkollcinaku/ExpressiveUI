# Scroll field

Material 3's scroll field: a wheel of numbers that goes round for ever, with the chosen one in the
middle. It is what Material's scrolling time picker is made of.

![An hour and a minute side by side, in light and dark](Images/scroll-field-overview.png)

```swift
ExpressiveScrollField("Hour", selection: $hour, in: 0...23)
    .frame(width: 100, height: 120)
```

Drag it, tap the number above or below, or change `selection`. The selection follows the wheel: it is
whichever value is nearest the middle, during a drag as well as after one. `onEditingChanged` says when
the wheel starts and when it has come to rest.

## Size

The field takes the size you give it. Values are always 66⅔ apart, a third of Compose's
`ScrollFieldHeight`, so 200 shows three whole ones and 120 shows the chosen one and the edges of its
neighbours.

## Your own values

The range is only what you count with. Draw each value from it, and say what it is for VoiceOver:

```swift
ExpressiveScrollField("Unit", selection: $unit, in: 0...1) { index, isSelected in
    ExpressiveScrollFieldItem(Text(units[index].symbol), isSelected: isSelected)
} valueLabel: {
    Text(units[$0].name)
}
```

`ExpressiveScrollFieldItem` is how the field draws a number: it grows and changes colour as it reaches
the middle. Any other view will do.

A 12-hour clock is `in: 1...12`.

## Changing it from outside

```swift
hour = 12                       // The wheel is there at once.
withAnimation { hour = 12 }     // The wheel turns to it.
```

These are Compose's `scrollToOption` and `animateScrollToOption`. The spring is the field's own,
whichever animation you name, and the values it passes on the way are not reported.

## States

![Enabled and disabled, in light and dark](Images/scroll-field-states.png)

`.disabled(true)` stops the wheel and fades it. A value ripples while it is pressed, in a box as wide as
its text and as tall as its place on the wheel.

## Geometry

| What | Value | From |
| --- | --- | --- |
| Container's corners | `large`, 16 | `ScrollFieldDefaults.shape` |
| Value to value | 66⅔ | `ScrollFieldHeight` / 3 |
| Value | `displayMedium` | `ScrollFieldDefaults.Item` |
| Value in the middle | `displayLarge` | `ScrollFieldDefaults.Item` |

Numbers have two digits at least, in the reader's own digits and without separators.

## Colour

| Part | Enabled | Disabled |
| --- | --- | --- |
| Container | `surfaceContainerLowest` | the same at 38% |
| Value | `outline` | `onSurface` at 38% |
| Value in the middle | `onSurface` | `onSurface` at 38% |

Change any of them with `colors: ExpressiveScrollFieldColors(…)`.

## Motion

Compose scrolls the field with a pager, and this follows its rules. A flick, 400pt a second or more,
goes on to the next value and never past it. A slower release goes to the nearest value, and it goes on
rather than back once the finger has gone more than half way past the last one. A finger that rests
before it lifts is a slow release, however fast it came.

The finger is counted from where it landed and the wheel from 8pt later, when it starts to turn. So a
slow drag of just over one value shows the next and then goes back. Compose does it, and it is copied
here.

| What moves | Spring |
| --- | --- |
| The wheel, let go | stiffness 400, no bounce |
| The wheel, tapped or stepped | stiffness 1500, no bounce |
| The number's size and colour | the motion scheme's `fastSpatial` |

A value more than three away is jumped most of the way to, as in `animateScrollToPage`.

## Accessibility

VoiceOver has one element with the title, the value and a swipe up or down for the next or the last. The
wheel has no ends to run into, so put the range in the title where it is not plain: "Year, 2000 to 2025".

With a keyboard the down arrow goes to the next value and the up arrow to the one before. That needs
iOS 17 or macOS 13.

The text and the space between the values grow with Dynamic Type. A number too wide for the field
shrinks to fit it, to half its size at most.

## Different from Android

- Tapping the value after the last goes on to it. Compose turns the wheel all the way back.
- A tap while the wheel turns goes to the value that was tapped. Compose's only stops the wheel, so of two
  quick taps on the next value the second undoes the first.
- The middle value is `displayLarge`. Compose names `displayLargeEmphasized`, which its default theme
  makes the same weight.
- The field takes a range where Compose takes a count and starts at zero.
- The corners follow the theme's `large`. Compose's are 16 whatever the theme says.
- The tint of keyboard focus stays inside the corners. Compose's is a plain rectangle that sticks out
  of them.
