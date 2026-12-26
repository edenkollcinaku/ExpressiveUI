# Dialog

A question that has to be answered before anything else happens, over the page it interrupts.

![An alert dialog without and with an icon, light and dark](Images/dialog-overview.png)

```swift
.expressiveAlert("Discard draft?", isPresented: $isDiscarding) {
    Button("Discard") { store.discard(draft) }
    Button("Cancel") {}
} message: {
    Text("What you have written so far will be gone.")
}
```

There are three:

| Modifier | For |
| --- | --- |
| `expressiveAlert` | A title, a message, and one or two buttons |
| `expressiveDialog` | Content of your own in Material's container |
| `expressiveFullScreenDialog` | A task of several steps on a phone, saved or abandoned as a whole |

All of them are shown in a window of their own, over bars and sheets, and with the presenting view's
environment. One may open another.

## Alert

Write the confirming button first. It goes at the trailing end, with the other before it. When the
two do not fit side by side each gets a row, trailing, and the confirming one is on top.

The buttons are drawn as Compose's `TextButton`, with 12 at either side and a pill that keeps its shape
when pressed. Pressing one closes the alert once its action has run, as in SwiftUI's own `alert`; in
Compose the button's `onClick` has to do the closing. A button with a `buttonStyle` of its own is left
alone, and closes the alert only if its action sets `isPresented`. Write the buttons one after the other
and not in a stack: the dialog places them, and VoiceOver's double tap or a `keyboardShortcut` closes the
alert only for a button that can be told from its neighbours.

Pass `icon:` for a hero icon over the title, which is then centred:

```swift
.expressiveAlert(
    "Sync over mobile data?", isPresented: $isAsking, icon: Image(systemName: "arrow.triangle.2.circlepath")
) { ... } message: { ... }
```

A message that is longer than the screen scrolls between the title and the buttons, which stay where
they are. With the accessibility text sizes all of the alert scrolls, since a large title and two large
buttons can fill a phone by themselves.

The first argument also takes a `Text`, for a title that is not in the string catalogue, or nil for none.

## Your own content

```swift
.expressiveDialog(isPresented: $isPickingRingtone) {
    RingtonePicker(selection: $ringtone)
        .padding(24)
}
```

The container comes with its colour, its corner and its limits of width, and with no padding: a list
wants less of it than a paragraph. `usesPlatformWidth: false` lets the content have more than the 320
Android keeps a dialog to on a phone.

## Full screen

![A full-screen dialog, light and dark](Images/dialog-full-screen.png)

```swift
.expressiveFullScreenDialog("New event", isPresented: $isAdding) {
    EventForm(event: $draft)
} action: {
    Button("Save") { store.add(draft); isAdding = false }
}
```

Compose has no component for this one. The sizes and colours here are the ones
[m3.material.io](https://m3.material.io/components/dialogs/specs) gives. It is meant for phones, so in
a window at least 600 wide and 480 tall the same content is shown as a dialog 560 wide instead.

The action does not close the dialog, since saving may fail. The close button does, and
`onDismissRequest` is the place to ask first:

```swift
.expressiveFullScreenDialog(
    "New event", isPresented: $isAdding,
    onDismissRequest: { if draft.isEmpty { isAdding = false } else { isDiscarding = true } }
) { ... }
```

`bottomBar:` adds a bar for actions that need more room than the top one has. Content is padded and
scrolls. Pass `scrollsContent: false` for a list or anything else that does that by itself.

## Sending it away

A tap outside sends a dialog away, and so does the Escape key or VoiceOver's two-finger scrub, which
stand in for Android's back gesture. `dismissal:` says which of them count: `[]` for a question that
has to be answered, `.escape` or `.outsideTap` for one of the two. A full-screen dialog listens to
Escape alone unless told otherwise, because a stray tap should not lose a form. A button with
`.keyboardShortcut(.cancelAction)` has the Escape key to itself.

With `onDismissRequest` they ask instead of doing: `isPresented` is left alone, and the closure
decides.

## Geometry

| Token | Value |
| --- | --- |
| `DialogMinWidth` / `DialogMaxWidth` | 280 / 560 |
| Android's own limit | 320 on a phone, 440 from 480 wide, 580 from 600 |
| `DialogTokens.ContainerShape` | corner extra large, 28 |
| `dialogPadding` | 24 |
| `IconSize` | 24 |
| `IconPadding`, `TitlePadding` | 16 below |
| `textPadding` | 24 below |
| `ButtonsMainAxisSpacing` | 8 |
| `ButtonsCrossAxisSpacing` | 8, less what 48pt targets add around 40pt buttons, which is all of it |

A dialog is as wide as its longest line, within those limits. Text that wraps gets all of the width
there is.

Full screen:

| Part | Value |
| --- | --- |
| Header and bottom bar | 56 |
| Close icon | 24, 16 from the edge |
| Title | 56 from the edge |
| Actions | text buttons, their labels 24 from the edge |
| Content | 24 all round |
| Corner | none, or 28 when it does not fill the window |

## Colour

| Part | Role |
| --- | --- |
| Container | `surfaceContainerHigh` |
| Icon | `secondary` |
| Title | `onSurface` |
| Message | `onSurfaceVariant` |
| Buttons | `primary` |
| Scrim | `scrim` at 60% |
| Full-screen container | `surface` |
| Full-screen header once scrolled | `surfaceContainer` |

`ExpressiveDialogColors` changes any of them. The 60% is Android's `backgroundDimAmount`, not a
Material token.

There is no shadow. `DialogTokens.ContainerElevation` is level 3, which Compose reads as a tonal
elevation of 0 and passes no shadow for.

## Motion

Compose does not animate a dialog. The window does, and Android animates windows by its own rules, so
these are measured from a phone and do not follow the motion scheme:

| | In | Out |
| --- | --- | --- |
| Dialog | 20pt up and a fade, standard easing, 220ms | 10pt further up and a fade, standard accelerate, 150ms |
| Scrim | linear, 132ms | linear, 90ms |
| Full screen | slides up, emphasized decelerate, 400ms | slides down, emphasized accelerate, 200ms |

Material names no numbers for the full-screen dialog. The pair here is the one its motion guide gives
to something that comes onto the screen and leaves it for good. With Reduce Motion on, all of them
only fade.

## Accessibility

VoiceOver goes into the dialog when it opens, cannot leave it while it is there, and goes back to the
page when it closes. It announces `paneTitle`, "Dialog" by default, and the title is a heading. An alert's
icon is left out, since the title says what it means.

The dialog is centred in what the keyboard leaves free, and gets shorter rather than going under it.
