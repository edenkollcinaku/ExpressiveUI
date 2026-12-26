# Snackbar

A brief message about something that just happened, at the bottom of the screen, with at most one
thing to do about it.

![A snackbar, light and dark](Images/snackbar-overview.png)

```swift
@StateObject private var snackbars = ExpressiveSnackbarHostState()

var body: some View {
    List(messages) { ... }
        .expressiveSnackbarHost(snackbars)
}

func delete(_ message: Message) {
    store.delete(message)
    Task {
        let result = await snackbars.showSnackbar("Message deleted", actionLabel: "Undo")
        if result == .actionPerformed { store.undelete(message) }
    }
}
```

`showSnackbar` suspends for as long as the snackbar is up and then reports what became of it, so the
call reads top to bottom — show it, wait, act on the answer — rather than as a callback. That is
Compose's shape, and it is the reason undo can live beside the delete it undoes instead of in a
closure somewhere else.

Material asks for one line of text, two at the outside, and one action. A snackbar is not a dialog:
nothing in it is the only way to do anything, and nothing in it should need a decision.

## The host

The state object holds the snackbar being shown; the host view draws it. `expressiveSnackbarHost(_:)`
is the overlay most screens want — bottom, inside the safe area, with Material's 12pt margin.

Where a screen has a navigation bar or a FAB, place the host yourself so it can be padded clear of
them, since Material asks for the snackbar above both:

```swift
content
    .overlay(alignment: .bottom) {
        ExpressiveSnackbarHost(snackbars)
            .padding(.horizontal, 12)
            .padding(.bottom, 12 + navigationBarHeight)
    }
```

On a wide window pass `alignment: .bottomLeading`. A snackbar stretched across a desktop window is a
banner, which is a different component with different rules.

To draw your own, pass a closure. It gets the `ExpressiveSnackbarData`, whose `performAction()` and
`dismiss()` are what end the snackbar and resume the `showSnackbar` waiting on it:

```swift
ExpressiveSnackbarHost(snackbars) { data in
    MyOwnSnackbar(data)
}
```

What it draws may need more than a message. Give `showSnackbar` an `ExpressiveSnackbarVisuals` of your
own, and the closure finds it again in `data.visuals`:

```swift
struct UploadFailed: ExpressiveSnackbarVisuals {
    let message: LocalizedStringKey = "The upload failed"
    let actionLabel: LocalizedStringKey? = "Retry"
    let fileName: String
}

await snackbars.showSnackbar(UploadFailed(fileName: file.name))
```

`ExpressiveSnackbar` also builds from its parts, with no host behind it — Compose's second
`Snackbar` overload, for the cases where the queue would be in the way: a snackbar that is simply
part of a layout, a preview, or a still.

```swift
ExpressiveSnackbar(message: "Message deleted", actionLabel: "Undo", action: { undo() })
```

With content of your own it is a container with three places in it, for text that is not in the string
catalogue or a message with an icon:

```swift
ExpressiveSnackbar {
    Text(verbatim: "\(file.name) was uploaded")
} action: {
    Button("Show") { show(file) }
}
```

The action is Compose's `TextButton`, with 12 at either side, in the snackbar's colour. `colors:` and
`shape:` change the rest.

A snackbar that *appears* in response to something wants the host, which is what times it out and
keeps two of them apart.

## One at a time

Calls queue. A second `showSnackbar` waits for the first snackbar to go rather than replacing it,
which is what Compose's mutex around `SnackbarHostState` does, and it is what keeps a burst of
messages from eating each other — three deletes in a row give three undos, in order, not one.

Cancel the task and the snackbar goes with it, reporting `.dismissed`; cancelling one that is still
queued drops it from the queue and lets the rest through. So a snackbar started from a `.task` leaves
when the view does, and nothing has to be torn down by hand.

`dismissCurrent()` takes the current one away as though it had timed out.

The host does the counting. A snackbar asked for while the host is not on screen waits for it, and has
its full time once it is back.

## Duration

| Duration | Seconds |
| --- | --- |
| `short` | 4 |
| `long` | 10 |
| `indefinite` | until answered, dismissed, or cancelled |

Leave `duration` nil for Material's own default, which is `short` with no action and `indefinite`
with one — a message with a button that times out is a button the user is racing. Compose spells that
as a default argument reading another parameter, which Swift cannot, hence the nil rather than a
literal `.short`.

Anything indefinite wants `withDismissAction: true`. There is otherwise no way out of it.

With VoiceOver or Switch Control on the first two are three times as long, since the speech can still be
running when four seconds are up. `expressiveSnackbarTimeoutScale(_:)` changes the three, and `.infinity`
leaves every snackbar up until it is answered. On Android the reader sets this for the whole phone, under
"Time to take action"; iOS has no such setting to ask.

## Geometry

| Token | Value |
| --- | --- |
| `SingleLineContainerHeight` | 48 |
| `TwoLinesContainerHeight` | 68 |
| `ContainerShape` | corner extra small, 4 |
| `ContainerMaxWidth` | 600, inside the padding |
| `HorizontalSpacing` | 16 |
| `HorizontalSpacingButtonSide` | 8, or 0 beside a close button |
| `TextEndExtraSpacing` | 8 |
| `HeightToFirstLine` | 30, to the first baseline when there are two lines |
| `IconSize` | 24, in a 48pt target |

The container is capped rather than run the width of a tablet, where a line of text that long has
stopped being glanceable. The heights are the least there is, and larger text makes the snackbar taller.

`actionOnNewLine: true` puts the action under the message, which is what a long action label needs. The
snackbar is then 92 tall for one line of text and 112 for two. Without an action it changes nothing. It is
a property of the snackbar view, so it is passed where you build one:
`ExpressiveSnackbarHost(snackbars) { ExpressiveSnackbar($0, actionOnNewLine: true) }`.

## Colour

| Part | Role |
| --- | --- |
| Container | `inverseSurface` |
| Text | `inverseOnSurface` |
| Action label | `inversePrimary` |
| Close icon | `inverseOnSurface` |

The snackbar is the one component here that inverts: dark in a light scheme and light in a dark one,
because it has to read as not part of the page it covers. `primary` on that background would be the
light scheme's purple on near-black, which fails contrast — `inversePrimary` is the accent picked for
the inverted surface, and it is what the action label is painted with.

`ContainerElevation` is level 3. Unlike the navigation bar, a snackbar floats over content that keeps
scrolling underneath it, so the shadow has something to fall on and is cast for real.

## Motion

A snackbar scales from 0.8 on the fast spatial spring and fades on the fast effects one, and leaves the
same way. The next one arrives as the last is leaving. With Reduce Motion on it only fades.

## Accessibility

VoiceOver reads the message and the action's label when the snackbar arrives, after whatever it is
saying. The snackbar is announced as an "Alert" on the way in, its message has a "Dismiss" action whether
there is a close button or not, and it goes on a two-finger scrub. The words are `paneTitle` and `dismissLabel` on
`ExpressiveSnackbarHost`.

The close button has a tooltip, as any button does that is only an icon.
