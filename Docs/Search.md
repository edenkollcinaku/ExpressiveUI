# Search

A capsule that takes a query, and the search view it expands into.

![A search bar, empty, with a query, and disabled, light and dark](Images/search-overview.png)

```swift
@State private var query = ""
@State private var searching = false

ExpressiveSearchBar(text: $query, isExpanded: $searching, placeholder: "Search songs") {
    ForEach(suggestions(for: query), id: \.self) { suggestion in
        Button(suggestion) {
            query = suggestion
            searching = false
        }
    }
}
```

Collapsed it is a 56pt capsule with a magnifying glass, and it does not take the keyboard: a tap
expands it, which is Compose's collapsed input field being `readOnly`. Expanded it takes focus, its
leading icon becomes a back arrow, and the `results` builder is what fills the search view.

The bar reports a query rather than owning one. `onSubmit` is the search itself — it fires on return
and the bar collapses, so the results of the query the user actually ran belong to the page, and the
search view is only the thing that collected it. That is the split the spec draws between a search
bar and a search view, and it is why this is not a `.searchable` replacement that owns a list.

## Placing it

Give it to the screen as a top inset, so the page scrolls under it:

```swift
content
    .safeAreaInset(edge: .top) {
        ExpressiveSearchBar(text: $query, isExpanded: $searching) { ... }
            .padding(.horizontal, 16)
    }
```

The bar fills the width it is given. Material asks for 16pt of margin either side of it on a phone.

## Where the results go

`presentation` is the choice the spec gives two components for:

| | |
| --- | --- |
| `.fullScreen` | The default, and Material's phone behaviour. The search view takes the screen: the input field moves to the top, the results fill everything under it. Compose's `ExpandedFullScreenSearchBar`. |
| `.docked` | The results drop below the input field, inside the bar's own surface, which grows to hold them. Compose's `ExpandedDockedSearchBar` — for a tablet or a desktop window, where a search view across the whole screen is far more room than a list of suggestions needs. |

A docked bar grows in place, so it wants to be in an overlay or an inset rather than in the middle
of a column it would push around.

`.fullScreen` is presented by the platform — a cover on iOS, a sheet on macOS, which has no cover —
rather than reimplemented, and the arrival is the platform's alone. Nothing here animates on top of
it: an animation spent on that surface reaches the update that first gives it and its results a
size, and a layout animated up from nothing is the contents flying in from a corner. What a cover
cannot be told on iOS 16 is how *it* should arrive either, so the surface slides up from the bottom
rather than growing out of the bar.

The docked table is the one this view animates itself, because its growth is a change to a surface
that is already on screen: it opens on the spatial spring.

## The table's height

Compose caps the docked table at two thirds of the window and floors it at 240dp. A SwiftUI view
cannot ask how tall the window is without a `GeometryReader` wrapped around the call site, so the
table is given a definite height instead, `tableHeight`, defaulting to that floor. The results are
scrolled inside it.

```swift
ExpressiveSearchBar(
    text: $query,
    isExpanded: $searching,
    presentation: .docked,
    tableHeight: 320
) { ... }
```

## Without a search view

Leave the `results` builder out and the bar is a plain docked search field: it takes the keyboard
where it stands, never expands, and needs no `isExpanded` to bind. That is the right shape for a
screen that filters a list it is already showing.

```swift
ExpressiveSearchBar(text: $filter, placeholder: "Search songs")
```

## The trailing slot

A clear button arrives on its own as soon as there is a query, and clearing keeps the keyboard —
the point of it is the next query. Anything passed as `trailing` is drawn after it, which is where
Material puts an avatar or a voice-search button.

```swift
ExpressiveSearchBar(text: $query, isExpanded: $searching, placeholder: "Search songs") {
    Button { startDictation() } label: { Image(systemName: "mic") }
} results: {
    ...
}
```

## Geometry

| Token | Value |
| --- | --- |
| `ContainerHeight` | 56 |
| `ContainerShape` | corner full — a capsule at 56pt |
| `SearchBarHorizontalPadding` | 16 |
| `LeadingIconSize`, `TrailingIconSize` | 24 |
| icon to text | 16 |
| divider | 1 |
| `DockedExpandedTableMinHeight` | 240 |
| input text, placeholder | `bodyLarge`, 16 |

`bodyLarge`'s 0.5 tracking is left at the system's. SwiftUI's `tracking` reaches a `Text` and not the
text inside a `TextField`, and a placeholder tracked wider than the query that replaces it would
shift as you typed.

## Colour

| Part | Role |
| --- | --- |
| Container | `surfaceContainerHigh` |
| Query | `onSurface` |
| Placeholder | `onSurfaceVariant` |
| Leading and trailing icons | `onSurfaceVariant` |
| Caret | `primary` |
| Divider | `outlineVariant` |

`surfaceContainerHigh` arrives with this component. It has a baseline value and a default in
`ExpressiveColors`'s initialiser, so existing call sites keep compiling; pass your own along with
the rest if your palette supplies one.

`SearchBarDefaults.TonalElevation` is level 0: the bar is not tinted up from the surface, it is
painted on a container token that is already a step above it. Its shadow is level 0 too while it is
a bar, and the spec's level 3 once it is a docked search view — a table floating over a page is only
visibly floating because of the page it does not cover.

Disabled drops the query, the placeholder, and both icons to `onSurface` at 38%, and the bar stops
expanding.

## Accessibility

The field carries the search-field trait and takes its spoken label from the placeholder, so
"Search songs" is what a screen reader announces rather than the query that happens to be in it. The
back and clear buttons are labelled "Back" and "Clear", looked up in your app's string table like
every other `LocalizedStringKey` in this library.
