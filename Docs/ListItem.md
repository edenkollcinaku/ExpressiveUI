# Lists

Material 3's `ListItem` and `SegmentedListItem`: one row, with a headline, a line above it, more below
it, and something at either end.

![A segmented list of settings, in light and dark](Images/list-overview.png)

```swift
ExpressiveSegmentedList {
    ExpressiveListItem("Wi-Fi", supporting: "Home") {
        path.append(.wifi)
    } leading: {
        Image(systemName: "wifi")
    } trailing: {
        Image(systemName: "chevron.forward")
    }
    ExpressiveListItem("Aeroplane mode", trailing: {
        Toggle(isOn: $aeroplane) { EmptyView() }.toggleStyle(.expressive)
    })
}
.expressiveListItemColors(.init(container: colors.surfaceContainer))
```

There are three views:

- `ExpressiveListItem` is a row, anywhere: in a stack, a `LazyVStack`, a `List`.
- `ExpressiveSegmentedList` stacks rows 2pt apart and gives the first and the last the list's own corners.
- `ExpressiveExpandableListItem` is a row that opens to show more of them.

## What a row does

It depends on what it is given.

| Given | A tap | Read as |
| --- | --- | --- |
| nothing | does nothing, and nothing shows | text |
| `action` | calls it | a button |
| `isSelected` and `action` | calls it | a button, selected or not |
| `isOn` | turns it over | a toggle |

```swift
ForEach(themes) { theme in
    ExpressiveListItem(Text(theme.name), isSelected: theme == selection) {
        selection = theme
    } leading: {
        ExpressiveRadioButton(isSelected: theme == selection, action: nil)
    }
}

ExpressiveListItem("Photos", isOn: $photos, leading: {
    ExpressiveTriStateCheckbox(state: .init(photos), action: nil)
})
```

A row does not draw a radio button or a checkbox by itself. One that is put in a slot should be there to
look at, with no action, and leave the tap to the row. A control that is meant to be pressed on its own can go
in a slot too, and keeps its action: a switch at the end of a row that opens a page, for instance. Give that one
a name, `Toggle("Alarm", isOn: $alarm).labelsHidden()`, for the reason under [Accessibility](#accessibility).

`isSelected` left out is not the same as `false`. A row that cannot be selected should not say that it is
not.

Holding a row down is a modifier:

```swift
ExpressiveListItem("Draft") { open(draft) }
    .expressiveListItemLongPress("Show actions") { showsActions = true }
```

It answers after 400ms, `getLongPressTimeout()`, with a tap of the haptics, and the row's own action is not
called when the finger lifts. The label is for VoiceOver, which lists it with the row's actions.

## Slots

![One, two and three lines](Images/list-lines.png)

`headline`, `overline`, `supporting`, `leading` and `trailing`. The first three take a `LocalizedStringKey`,
or a `Text` for a string that comes from somewhere else. There is also an initialiser where all five are
view builders.

A `Text` in any slot is set on Material's line for that slot, and an `Image` gets the 24pt box of an icon. That
goes for an `if` between two of them as well. Any other view is given the slot's font and colour and keeps its
own size, so an avatar or a thumbnail needs a frame. An `Image` with modifiers on it is one of those too. For an
icon in a colour of its own, leave the image alone and colour the row's slot:

```swift
ExpressiveListItem("Delete", action: delete, leading: { Image(systemName: "trash") })
    .expressiveListItemColors(.init(headline: colors.error, leading: colors.error))
```

A slot with no view in it takes no room.

An end that is wider than what it needs, which is what a `Toggle` is, gets what it needs. The text has the
rest.

A control at either end takes up 20pt at least and not 48, because the padding beside it counts too. A row of
one line with a switch in it is therefore 56pt high like the others. A finger still has all of the 48.

## States

![Enabled, selected, dragged and disabled](Images/list-states.png)

`isDragged` is for a list whose rows can be moved. It only draws the row as one that has been picked up.
Moving it about is up to the list, as it is in Compose.

## In a segmented list

![The corners of a segmented list, and of one with a single row](Images/list-segments.png)

`ExpressiveSegmentedList` finds its own ends, so rows can come and go. It makes all of them at once, which
is right for a page of settings and wrong for a thousand messages. In something lazy, say where each row is:

```swift
ScrollView {
    LazyVStack(spacing: ExpressiveListItemLayout.segmentedGap) {
        ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
            ExpressiveListItem(Text(message.subject)) { open(message) }
                .expressiveListItemShapes(.segmented(index: index, count: messages.count))
        }
    }
}
```

In SwiftUI's `List`, take away what it adds to a row:

```swift
List(messages) { message in
    ExpressiveListItem(Text(message.subject)) { open(message) }
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
}
.listStyle(.plain)
```

## A row that opens

```swift
ExpressiveExpandableListItem(isExpanded: isExpanded) {
    ExpressiveListItem("Photos") { isExpanded.toggle() } trailing: {
        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
    }
} rows: {
    ExpressiveListItem("Screenshots", isOn: $screenshots)
    ExpressiveListItem("Camera", isOn: $camera)
}
```

This is Google's `SegmentedListItemWithExpansionSample` as a view. The rows slide out from under the header,
`expandVertically` on the `fastSpatial` spring, and go a little too far before they settle. What is below
moves with them. VoiceOver says "Expanded" or "Collapsed" after the header's name; both words are
parameters.

It can stand alone or be one of the rows of an `ExpressiveSegmentedList`, whose corners go to whichever row
is the last one at the time.

## Geometry

| Token | Value |
| --- | --- |
| `ItemOneLineContainerHeight` | 56, at least |
| `ItemTwoLineContainerHeight` | 72, at least |
| `ItemThreeLineContainerHeight` | 88, at least |
| `ItemLeadingSpace` / `ItemTrailingSpace` | 16 |
| `ItemTopSpace` / `ItemBottomSpace` | 10 |
| `ItemBetweenSpace` | 12, between the slots |
| `ItemLeadingIconSize` / `ItemTrailingIconSize` | 24 |
| `SegmentedGap` | 2 |

An overline or a supporting text makes two lines. Both make three, and so does a supporting text that wraps.
A headline that wraps makes the row taller and nothing else.

Everything in a row is centred, each slot by itself, until there is 60pt or more between the paddings.
From there on the slots start at the top, so that an icon stays beside the headline it belongs to. That is
every row of three lines. `ExpressiveListItemLayout` has another alignment or another padding, if the design
asks for one:

```swift
.expressiveListItemLayout(.init(verticalAlignment: .center))
```

`.baseline` is the layout of `ListItem` before Expressive, which Compose still has under a deprecated
initialiser: square corners, 16pt between the slots, 8pt above and below or 12 on three lines.

## Shape

| State | Corners |
| --- | --- |
| Resting | extra small, 4 |
| Hovered | medium, 12 |
| Focused | large, 16 |
| Selected | large, 16 |
| Dragged | large, 16 |
| Pressed | large, 16 |

The lowest in the table wins when there are several. In a segmented list the resting shape has large corners
at the list's ends. All of it can be replaced with `.expressiveListItemShapes(_:)`.

## Colour

| Part | Resting | Selected | Dragged | Disabled |
| --- | --- | --- | --- | --- |
| Container | `surface` | `secondaryContainer` | `tertiaryContainer` | `surface` |
| Headline | `onSurface` | `onSecondaryContainer` | `onTertiaryContainer` | `onSurface`, 38% |
| Everything else | `onSurfaceVariant` | `onSecondaryContainer` | `onTertiaryContainer` | `onSurface`, 38% |

On a page that is `surface` too, only the state of a row shows. Google's samples put a segmented list on
`surfaceContainer`, with `.expressiveListItemColors(_:)`. That changes the resting colour alone. A disabled
row is still on `surface` unless `disabled` in the same struct says otherwise.

Only a dragged row has a shadow, level 4. `.expressiveListItemElevation(_:dragged:)` changes it.

## Motion

Corners and the shadow move on `fastSpatial`, colours on `defaultEffects`. A row that changes its place in a
segmented list takes its new corners at once.

What a tap changes in the slots, one icon for another or a different text, changes at once, as it does on
Android. To animate it, use `withAnimation` in the action. Before iOS 17 and macOS 14 an icon that changes when
its row is selected fades with the colour.

## Accessibility

A row is one element: overline, headline, supporting text, then what is at the end. A row that toggles reads as a
toggle, whatever is drawn in its slots.

A control with an action of its own, in a row that has one as well, is listed among the row's actions under its
own name. One without a name cannot be reached.

Rows that can be pressed are at least 48pt high, which only matters if you make them smaller.

Heights are minimums and text wraps, so a row grows with Dynamic Type. Icons do not, as on Android.

## Differences from Android

- Compose has every `SegmentedListItem` told its index and the count. The container here does it.
- In Google's sample the rows have all four corners round while they are closing, because the count has
  already changed. Here they keep the shape they had.
- `isSelected` reads as a selected button. iOS has no radio button to read it as.
- TalkBack stops at a row and again at a control in it. Here the two are one stop. A switch in a row with an
  action gives the row its value, and the double tap is still the row's.
