# Split button

Material 3's split button: a button for the main action, and a narrower one beside it that opens what
is related to it.

![The four variants closed, open and disabled, in light and dark](Images/split-button-overview.png)

```swift
@State private var showsOptions = false

ExpressiveSplitButton("Edit", systemImage: "pencil", isExpanded: $showsOptions) {
    edit()
}
.expressiveDropdownMenu(isPresented: $showsOptions, items: [
    ExpressiveMenuItem("Rename") { rename() },
    ExpressiveMenuItem("Duplicate") { duplicate() }
])
```

## What it opens

The trailing button is a toggle and has no menu of its own. Compose has it the same way:
`SplitButtonLayout` takes two buttons, and its sample adds the menu. So it can open a [menu](DropdownMenu.md), a
sheet, or something of yours. While `isExpanded` is true the trailing button is a circle with a state
layer over it, and the arrow points up.

For a trailing button that only does something, there is an initialiser with a second action. It has no
open state:

```swift
ExpressiveSplitButton("Send", trailingLabel: "Schedule", trailingAction: { schedule() }) {
    send()
}
```

## Variants

`variant:` is the [button's](Button.md#variants): `.filled`, `.tonal`, `.elevated` or `.outlined`, for
both halves. Compose has no split button for `.text`. `colors:`, `borderWidth:` and `elevation:` replace
what comes with the variant, as they do for the button.

## Content

`systemImage:` by itself, with `showsLabel: false`, leaves the label to VoiceOver. `labelContent`,
`iconContent` and `trailingContent` each take a view:

```swift
ExpressiveSplitButton("Edit", isExpanded: $showsOptions) { edit() }
    .labelContent { Text(verbatim: document.name) }
    .trailingContent { Image(systemName: "gearshape") }
```

A label that is too long wraps, and both halves grow. The trailing one keeps its width.

## Sizes

![The five sizes](Images/split-button-sizes.png)

| Size | Height | Leading padding | Trailing width | Trailing icon | Inner corners | Pressed |
| --- | --- | --- | --- | --- | --- | --- |
| `.extraSmall` | 32 | 12, 10 | 48 | 22 | 4 | 8 |
| `.small` (default) | 40 | 16, 12 | 48 | 22 | 4 | 12 |
| `.medium` | 56 | 24, 24 | 56 | 26 | 4 | 12 |
| `.large` | 96 | 48, 48 | 96 | 38 | 8 | 20 |
| `.extraLarge` | 136 | 64, 64 | 136 | 50 | 12 | 20 |

They are Compose's `SplitButtonXSmallTokens` to `SplitButtonXLargeTokens`. The label and the leading
icon are those of the [button](Button.md#sizes) of the same size. The halves are 2 apart, and neither is
narrower than 48. The button reserves 48pt of height to touch, and all of it answers to a finger.

`spacing:` puts something else between the halves. `leadingContentPadding:` and `trailingContentPadding:`
are the space around the label and around the arrow, in place of what the table says.

## Corners

The outer corners are full. The inner ones, where the halves face each other, are small, and a press
opens them up on the half under the finger. A button by itself does the opposite and gets squarer.

The arrow is not quite in the middle of its half. It is moved towards the small corners by 11% of the
difference between them and the round ones, because there is more to see on that side. In the circle it
is in the middle.

## Motion

| What | Spring |
| --- | --- |
| Corners, and the arrow moving to the middle | `defaultEffects`, which has no bounce |
| The arrow turning over | a spring of its own, damping 1 and stiffness 1500 |
| Colours, and the state layer while it is open | none, they change at once |

## Disabled

`disabled(_:)` disables both halves, and `isLeadingEnabled:` and `isTrailingEnabled:` one of them.
The colours are the button's.

## Accessibility

VoiceOver reads two buttons. The trailing one is "More options", with "Expanded" or "Collapsed" after
it. `trailingLabel:`, `expandedValue:` and `collapsedValue:` change the words, and they should be about
what it opens: "More ways to edit" says more than "More options".

Everyone else reads the label too, in the [tooltip](Tooltip.md) that holding the trailing button shows, or
resting a pointer on it.

## Differences from Android

- At `.extraSmall` both halves are 32 tall. Compose's leading button has a minimum of 40 of its own, and
  in Google's sample it is taller than the trailing one.
- The halves are one view here and not two that you put side by side. They share the size, the variant,
  the colours, the border and the shadow, and the corners are the size's own. Compose's `LeadingButton`
  and `TrailingButton` each take their own.
