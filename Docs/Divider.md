# Divider

A thin line between two things. Compose's `HorizontalDivider` and `VerticalDivider`.

![Dividers between rows, inset from the edge, and upright, in light and dark](Images/divider-overview.png)

```swift
VStack(spacing: 0) {
    ProfileRow()
    ExpressiveDivider()
    SettingsRow()
}
```

It is as long as the space it is given. To start it where the text of a row starts, pad it:

```swift
ExpressiveDivider().padding(.leading, 16)
```

## Upright

```swift
HStack(spacing: 0) {
    Text("Day")
    ExpressiveDivider(.vertical)
    Text("Week")
}
.frame(height: 48)
```

The axis is the direction the line runs in, and it is always yours to say, where SwiftUI's `Divider`
works it out from the stack it is in. An upright divider is as tall as it is allowed to be, so the
row needs a height.

## Geometry

| Token | Value |
| --- | --- |
| `Thickness` | 1 |

`thickness` takes any width in points. `ExpressiveDivider.hairline` is a single pixel on any screen,
and like Compose's `Dp.Hairline` it takes up no room: what comes after it does not move.

## Colour

`outlineVariant`, unless you pass a `color`. SwiftUI's own `Divider` uses the system's separator
colour, which does not follow the theme.

## Accessibility

A divider is hidden from VoiceOver. It says nothing that the grouping of the content does not.
