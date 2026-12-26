# Search

Material 3's search bar, the view of suggestions or results that it opens, and the app bar it stands
in at the top of a page.

![A search bar, empty, with a query, and disabled, in light and dark](Images/search-overview.png)

```swift
@State private var query = ""
@State private var isSearching = false

ExpressiveSearchBar(
    text: $query, isExpanded: $isSearching, placeholder: "Search songs", onSubmit: search
) {
    ForEach(suggestions(for: query), id: \.self) { suggestion in
        Button(suggestion) {
            query = suggestion
            isSearching = false
        }
    }
}
```

Closed, it is a bar with a magnifying glass, and a tap anywhere on it opens the view. That takes the
keyboard, the magnifying glass becomes a back arrow, and `results` is shown under the field.

The view is where a query is made. What the query finds belongs to the page: `onSubmit` is called on
return, and the view closes.

## Where the results go

![Docked, docked with a gap, full screen, and full screen contained](Images/search-presentations.png)

| `presentation` | |
| --- | --- |
| `.fullScreen` | The bar grows until it is the whole window, with the results under a line. `ExpandedFullScreenSearchBar`, for a phone, and what you get unless you say otherwise. |
| `.fullScreenContained` | The whole window as well, but the field keeps the shape and the place of the bar, on a view that fades in behind it. `ExpandedFullScreenContainedSearchBar`, and the one Expressive goes with an app bar. |
| `.docked` | The results open under the field, on one surface with it and as wide as the bar. `ExpandedDockedSearchBar`, for a tablet or a desktop window. |
| `.dockedWithGap` | The bar stays as it is and the results drop from under it, with a scrim over the page. `ExpandedDockedSearchBarWithGap`. |

All four are drawn over the window, so nothing on the page moves, wherever in it the bar is.

Docked results are as tall as they are, but with the field no less than 240 and no more than two thirds
of the window, or half of it with a gap. They scroll if there is more. `tableHeight` gives them a height
instead.

A docked view opens downwards and stops at the end of the window, or at the keyboard. For a bar low on
the page take one of the full-screen two.

In all four `results` stand in a scroll view already. A long list goes into a `LazyVStack`, not a `List`.

The back arrow closes the view, and so do Escape and, where the results are docked, a tap outside.
The scrim closes on a tap. Without one the view closes as soon as a finger comes down.

A bar that is disabled while its view is open takes no typing and its results cannot be pressed, but the
view can still be closed.

## In an app bar

![An app bar with a search bar, at the top of a page and with the page under it](Images/search-app-bar.png)

```swift
ScrollView { … }
    .expressiveSearchAppBar {
        ExpressiveSearchAppBar {
            ExpressiveSearchBar(
                text: $query, isExpanded: $isSearching, presentation: .fullScreenContained
            ) { … }
        } navigationIcon: {
            Button { openMenu() } label: { Label("Menu", systemImage: "line.3.horizontal") }
        } actions: {
            Button { openAccount() } label: { Label("Account", systemImage: "person.crop.circle") }
        }
    }
```

This is `AppBarWithSearch` with its `enterAlwaysSearchBarScrollBehavior`. The bar goes off the top with
the content and comes back as soon as the content is scrolled down again, from anywhere. Let go of half
way, it goes to the nearer end. It can be dragged by itself too, and `scrollsAway: false` keeps it
where it is.

The search bar is as wide as it needs, from 360 to 720, in the middle of the room the icons leave. On a
phone that is all of it.

The app bar does not paint the status bar, on Android either, so the content is seen under the clock
once it has scrolled.

## Without a view

Leave out `isExpanded` and `results` and it is a field that is typed in where it stands, for a page that
filters a list it is already showing:

```swift
ExpressiveSearchBar(text: $filter, placeholder: "Search songs")
```

## The slots

```swift
ExpressiveSearchBar(text: $query, isExpanded: $isSearching, placeholder: "Search songs") {
    Button { startDictation() } label: { Label("Dictate", systemImage: "mic.fill") }
} results: { … }
```

A button in the trailing slot is an icon button. A clear button stands before it while there is text in
the field, and clearing leaves the keyboard up. Compose has neither the clear button nor a view that
closes on return, and leaves both to you: `showsClearButton: false` and `collapsesOnSubmit: false` do
the same here.

Another initialiser takes everything `InputField` does. It has a prefix and a suffix, line limits, a text
style, shapes, and a leading icon that is told whether the view is open:

```swift
ExpressiveSearchBar(
    text: $query, isExpanded: $isSearching, placeholder: Text(verbatim: library.searchPrompt)
) { isExpanded in
    if isExpanded {
        Button { isSearching = false } label: { Label("Close", systemImage: "chevron.backward") }
    } else {
        Image("logo").resizable().frame(width: 24, height: 24)
    }
} results: { … }
```

Keyboards are SwiftUI's to set, with `keyboardType(_:)`, `autocorrectionDisabled()` and the rest on the
outside.

## Opening it yourself

Set `isExpanded`. A bar that is made with it true starts out open, and a change in a transaction that has
`disablesAnimations` is not animated, which is Compose's `snapTo`.

`progress` is told how far open the view is, from 0 to 1, on every frame while it moves. Compose's sample
takes the icons of the app bar away while the search is open; `isExpanded` is enough for that, and
`progress` is there for something that has to keep in step.

## Geometry

| `material3` | Value |
| --- | --- |
| `SearchBarDefaults.InputFieldHeight` | 56 |
| `SearchBarMinWidth` / `SearchBarMaxWidth` | 360 / 720 |
| `SearchBarDefaults.inputFieldShape` | fully round |
| `SearchBarDefaults.dockedShape` | `extraLarge`, a corner of 28 |
| `SearchBarDefaults.dockedDropdownShape` / `dockedDropdownGapSize` | a corner of 12 / 2 |
| `DockedExpandedTableMinHeight` | 240 |
| `DockedExpandedTableMaxHeightScreenRatio` | 2/3, and 1/2 with a gap |
| `SearchBarVerticalPadding` | 8 above and below the field on a full screen, 4 when it is contained |
| `SearchBarIconOffsetX` | 4. The icon is 16 from the edge and the text 52 |
| `DividerDefaults.Thickness` | 1 |
| `AppBarWithSearch` | 64 high, 4 outside the icons and 8 either side of the search bar |
| Type | `bodyLarge` |

A bar fills the width it is offered, up to 720. With `fixedSize(horizontal: true, vertical: false)` it is
360, or as wide as its text.

## Colour

| Part | Role |
| --- | --- |
| Bar, full screen and docked results | `surfaceContainerHigh` |
| Behind a contained view | `surfaceContainerLow` |
| Leading icon, query | `onSurface` |
| Trailing icons, placeholder, prefix and suffix | `onSurfaceVariant` |
| Caret | `primary` |
| Line over the results | `outline` |
| Scrim | `scrim`, 32% |
| Disabled icons, query and placeholder | `onSurface`, 38% |
| App bar, and with the page under it | `surface`, `surfaceContainer` |
| Bar in an app bar with the page under it | `surfaceContainerHighest`, or no change if the view is contained |
| Icons of the app bar | `onSurface` in front, `onSurfaceVariant` after |

`ExpressiveSearchBarColors` and `ExpressiveSearchAppBarColors` override them. Everything is at elevation 0
unless you ask for more, as in Compose: the view is told from the page by its colour, its line or its
scrim, not by a shadow.

## Motion

| | Opening | Closing |
| --- | --- | --- |
| `.fullScreen`, `.docked` | `slowSpatial` | `defaultSpatial` |
| `.fullScreenContained` | `fastSpatial` | `fastSpatial` |
| `.dockedWithGap` | `defaultSpatial` | `fastSpatial` |

The surface is laid out anew on every frame between the bar and its place, and the results come up with
it. In the two views where the bar stays a bar, the results fade in over 100ms, 50ms after it sets out,
and slide down from behind the bar where there is a gap. The app bar settles, and changes colour, on
`defaultEffects`.

## Accessibility

The closed bar is a search field that opens on activation. Once it is open VoiceOver is kept in the view,
and the field has the keyboard. The placeholder is the field's name, "Suggestions below" is its hint, and
the two-finger scrub closes the view.

On a keyboard, down or any letter opens a bar that has the focus, from iOS 17 and macOS 14. Escape closes
it.

Held, the back and clear buttons say what they do in a tooltip. `ExpressiveSearchBarLabels` has those
words and the ones that are only spoken, for an app that is not in English.

## Not as on Android

- There is no predictive back, because iOS has no gesture that would drive it.
- The down key opens the view but does not go on into the results. Tab does.
- A held scrim does not ripple. On Android the whole page darkens under the finger.
- The results run under the home indicator, and can be scrolled clear of it and of the keyboard.
