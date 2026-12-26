# Dropdown field

A text field that is filled in from a menu: Material 3's `ExposedDropdownMenuBox`. It is what a form uses
to choose one of several things, or to suggest them while someone types.

![A field with its menu open, and one being typed in, in light and dark](Images/dropdown-field-overview.png)

```swift
ExpressiveDropdownField("Size", selection: $size, options: ["Small", "Medium", "Large"])

ExpressiveDropdownField("Country", selection: $country, options: countries) { $0.name }
```

The selection may be optional, and the field is empty while it is nil. The closure says what an option is
called. Left out, it is whatever the option prints as. With no options there is no menu.

Given a text and not a selection, the field can be typed in and the menu offers what matches:

```swift
ExpressiveDropdownField("City", text: $city, options: cities)
```

The options are suggestions then, and whatever is typed stays. The menu opens when the field is tapped,
shuts when nothing matches, and comes back when something does.

`filter` decides what matches. `.subsequence` finds the letters in the order they were typed, with
anything between them, and underlines them. `.none` offers every option. For another rule, give the parts
to underline, or nil to leave the option out:

```swift
ExpressiveDropdownField("City", text: $city, options: cities, filter: .init { city, text in
    if text.isEmpty { return [] }
    return city.range(of: text, options: [.anchored, .caseInsensitive]).map { [$0] }
})
```

## The field

![Empty, chosen, open, with an icon, in error and disabled, filled and outlined](Images/dropdown-field-states.png)

It is an [`ExpressiveTextField`](TextField.md) with an arrow in its trailing slot, and takes the same
`variant`, `labelPosition`, `supportingText`, `isError`, `shape` and `colors`. The last closure is the
leading icon.

## Putting one together

For icons in the menu, options that are disabled, or more in the field, use the modifier:

```swift
ExpressiveTextField("Assignee", text: .constant(assignee.name), isReadOnly: true) {
    Avatar(assignee)
} trailingIcon: {
    ExpressiveDropdownIcon()
}
.expressiveExposedDropdownMenu(isExpanded: $isExpanded, items: people.map { person in
    ExpressiveMenuItem("", supportingText: "\(person.role)", isEnabled: person.isActive) { assignee = person }
        .labelContent { Text(verbatim: person.name) }
})
```

`ExpressiveDropdownIcon` finds out by itself whether the menu is open. The items are those of the
[dropdown menu](DropdownMenu.md). They are inset by 16 and set in `bodyLarge`, to line up with the text of
the field, unless they say otherwise.

| Parameter | Compose |
| --- | --- |
| `isEditable` | `ExposedDropdownMenuAnchorType.PrimaryEditable`, or `PrimaryNotEditable` |
| `isMenuEnabled` | `menuAnchor(enabled:)`. If false, pressing the field does not open the menu, and only `isExpanded` does |
| `matchesFieldWidth` | `matchAnchorWidth` |
| `maxHeight` | `Modifier.heightIn(max:)` on the menu |

![A standard menu, a vibrant one, and one in groups](Images/dropdown-field-menus.png)

With a closure in place of `items`, the menu is any view. An `ExpressiveMenu` there is one in
[groups](Menu.md), and is as wide as the field too:

```swift
.expressiveExposedDropdownMenu(isExpanded: $isExpanded) {
    ExpressiveMenu(groups: [
        ExpressiveMenuGroup(items: sizes),
        ExpressiveMenuGroup("Made to order", items: madeToOrder)
    ])
}
```

## Opening and closing

A tap anywhere on the field gives it the focus and opens the menu, and a second one closes it. A touch
outside closes it as it lands, and the page gets the touch as well. Choosing an item closes it. The
field stays lit afterwards, since it still has the focus.

In a field that is typed in, the keyboard stays up while the menu is used. Return on the keyboard on the
screen puts it away and leaves the menu open, as Done does on Android.

A list too long for the screen opens at its top, also when what is chosen is further down. `initialItem` on
the modifier says where to open it instead.

With a keyboard that is plugged in:

| Key | |
| --- | --- |
| Return | Opens the menu. In the menu, chooses the item |
| Space | The same, but types a space in a field that can be typed in, until an item is reached |
| Down, Up, Tab, Shift and Tab | From item to item. The first of them goes to the first one |
| Escape | Closes the menu, and leaves a dialog or a sheet it is in as it was |

A menu opened from the keyboard starts at its first item. In a field that is being typed in it waits for
an arrow, so that Return does not choose something nobody looked at.

## Geometry

| Token or constant | Value |
| --- | --- |
| Width | the field's, from side to side of its container |
| Place | against the field, under it if the menu fits there and over it if not |
| `MenuVerticalMargin` | 48 kept free at the far end, when the menu is as tall as it can be |
| Height | the larger of the spaces under and over the field, less that margin |
| `menuMaxHeight` of a field that is typed in | 280, as in Google's sample |
| `ExposedDropdownMenuDefaults.ItemContentPadding` | 16 at the sides |
| Shape, choosing | `standaloneGroupShape`, a corner of 16 |
| Shape, typing, and of the modifier | `MenuTokens.ContainerShape`, a corner of 4 |
| Arrow | 24, in the field's trailing slot of 48 |

The space ends at the keyboard while it is up. The menu never covers the field.

## Colour

| Part | Colour |
| --- | --- |
| The field | as any [text field](TextField.md#colour). It is lit while the menu is open |
| Menu, choosing | `surfaceContainerLow`, at level 2 |
| Chosen option | `tertiaryContainer`, with `onTertiaryContainer` on it |
| Menu, typing, and of the modifier | `surfaceContainer`, at level 2 |

`menuColors` takes `.vibrant`, or either of the two with some of its colours changed.

## Motion

The menu grows out of the edge of the field it is against, in the time and on the springs of the other
[menus](Menu.md#motion). The arrow turns over at once, as it does in Compose.

## Accessibility

VoiceOver reads a field to choose with as a button: its label, the option that is chosen, and "Expanded"
or "Collapsed". A field that is typed in stays a text field, and its arrow is a button of its own, "Toggle
dropdown menu". `labels` changes these words.

When VoiceOver opens the menu from either of them it moves to the menu, and nothing behind it can be
reached until it closes. The two-finger scrub closes it.

The type follows Dynamic Type, and the field and the items grow with it.

## What is not Android's

- The focus stays in the field while a keyboard moves through the menu. Compose moves it to the item.
  It looks the same, except that typing goes on working.
- On iPhone and iPad a field to choose with cannot have the focus in a row of a `List` or a `Form`, where
  SwiftUI only gives it to what is typed in. It works by touch there, and of the keys only Escape closes
  the menu, if no button of the page has it.
- Before iOS 17 and macOS 14 the only key is Escape, since SwiftUI reports no others. The menu is opened by
  touch there, and a field to choose with is lit only while its menu is open.
- The text of a field to choose with cannot be selected. On Android a long press offers "Select all".
- Compose forgets the 38% on the label of a filled field that is disabled. It is faded here, as its
  token says.
- `isEditable` is one setting for the field and its arrow, where Compose gives each an anchor type.
