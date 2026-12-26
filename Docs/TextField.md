# Text field

Material 3's `TextField` and `OutlinedTextField`, and the two that take a password.

![A filled and an outlined field, empty and focused, in light and dark](Images/text-field-overview.png)

```swift
ExpressiveTextField("Email", text: $email)

ExpressiveTextField("Email", text: $email, variant: .outlined, supportingText: "We never share it") {
    Image(systemName: "envelope")
}
```

The text is typed into a SwiftUI `TextField`, so whatever shapes one works from the outside:

```swift
ExpressiveTextField("Email", text: $email)
    .keyboardType(.emailAddress)
    .textContentType(.emailAddress)
    .submitLabel(.next)
    .focused($focus, equals: .email)
    .onSubmit { focus = .password }
```

A tap anywhere on the container focuses the field, as on Android.

Filled stands out more, for a field on its own or among other content. Outlined is lighter, for a
form, where several filled fields together would be heavy.

## Anatomy

![The parts of a filled and an outlined field](Images/text-field-anatomy.png)

1. **Container** — 56pt, or taller with more lines. Clear in an outlined field.
2. **Leading icon** — 24pt in a slot of 48.
3. **Label** — over the text while the field is empty, out of its way once it is focused or filled.
4. **Input text**
5. **Trailing icon** — the same slot at the other end. It turns with the field when there is an error.
6. **Active indicator** — 1pt, 2pt while focused. Filled only.
7. **Supporting text** — under the container. In an error it is where to say what is wrong.
8. **Container outline** — 1pt, 2pt while focused. Outlined only, and broken where the label stands.

## Slots

![Fields with icons, a prefix and suffix, a placeholder and several lines](Images/text-field-slots.png)

```swift
ExpressiveTextField("Amount", text: $amount, placeholder: "0.00", prefix: "$", suffix: "USD")

ExpressiveTextField("Notes", text: $notes, lineLimits: .multiLine(3...5))
```

Words are passed as text. A second initialiser takes a view for every slot, which is also the way
to pass a string only known at run time:

```swift
ExpressiveTextField(text: $name, isError: !isValid) {
    Text(verbatim: field.title)
} trailingIcon: {
    if !isValid { Image(systemName: "exclamationmark.circle.fill") }
} supportingText: {
    if !isValid { Text("Use the name on your passport") }
}
```

Each slot hands its colour on as `\.expressiveContentColor`, so a button in the trailing slot is drawn,
and ripples, in the colour of the state the field is in.

While the label lies over an empty field the placeholder, prefix and suffix are not shown, because
it is where they would be. Keep the label up with `.inside(isAlwaysMinimized: true)` if they should
be seen from the start.

A field of several lines grows from the first number to the second and then scrolls. Given less
height than that it gives up lines, down to one. A prefix or suffix that is too long for the field
wraps, and the text gets what is left.

## Label position

![A label inside the container, in its edge, and above it](Images/text-field-label-positions.png)

`labelPosition` is Compose's `TextFieldLabelPosition`. Left alone it is `.inside()` for a filled field
and `.cutout()` for an outlined one, and either takes any of the three. `.above()` is always small.
`minimizedAlignment` and `expandedAlignment` move the label along its edge.

The label's type follows it by itself. For something else that should move with it, a view in the label
slot can read `\.expressiveTextFieldLabelProgress`: 0 over the text, 1 out of its way. It is Compose's
`labelMinimizedProgress`.

## States

![Empty, focused, filled, error and disabled, in light and dark](Images/text-field-states.png)

Disabled wins over error, and error over focused. `.disabled(true)` disables a field; `isReadOnly`
leaves it looking as it was, and lets the text be focused, scrolled, selected and copied but not
changed.

## Passwords

```swift
@State private var password = ""
@State private var isRevealed = false

ExpressiveSecureField("Password", text: $password, isRevealed: $isRevealed)
    .textContentType(.password)
```

Given a binding, the field draws the eye that Google's sample puts in the trailing slot. Moving
between hidden and shown leaves the keyboard up and the text as it was. Given a plain `Bool`, or
nothing, the slot is yours, and `ExpressiveRevealButton` is the eye on its own.

## Expressive

![Tonal fields, joined and outlined](Images/text-field-tonal.png)

```swift
ExpressiveTextField(
    "First name", text: $firstName,
    shape: ExpressiveCornerShape(topLeading: 12, topTrailing: 12, bottomLeading: 4, bottomTrailing: 4),
    colors: .tonal
)
```

`.tonal` is `tonalColors()`, and a corner of 12 is `roundedShape`. Two fields 2pt apart with their
facing corners at 4 are Google's own sample of a connected pair. An outlined one keeps its label
`.inside()`, as there is a fill for the label to sit on.

## Geometry

| `material3` | Value |
| --- | --- |
| `TextFieldDefaults.MinHeight` / `MinWidth` | 56 / 280 |
| `UnfocusedIndicatorThickness` / `FocusedIndicatorThickness` | 1 / 2 |
| `contentPaddingWithLabel` | 16 at the sides, 8 above and below |
| `contentPaddingWithoutLabel`, and outlined | 16 all round |
| Icon slot | 48, with the text 4 from it |
| `PrefixSuffixTextPadding` | 2 |
| `OutlinedTextFieldInnerPadding` | 4, either end of the gap in the outline |
| `supportingTextPadding` | 4 above, 16 at the sides |
| Shape | `extraSmall`, a corner of 4: the top two of a filled field, all four of an outlined one |
| Type | `bodyLarge` for the text and an expanded label, `bodySmall` for a small label and the supporting text |

An outlined field with a label is 64 tall and not 56. The label stands half out of the border, and
the 8 it takes up is part of the field, so that it does not land on whatever is above.

A field is as wide as it is offered. Left to itself, with `.fixedSize()`, it is 280 or its text.

The platform's text field is not as tall as its own text: 21pt for a 16pt font and 22 while it is
empty. So the line comes from the type scale and the field is hung from its baseline on it, which
keeps the text still as the first letter is typed, and level with a placeholder or prefix beside it.

## Colour

| Part | Unfocused | Focused | Error | Disabled |
| --- | --- | --- | --- | --- |
| Container, filled | `surfaceContainerHighest` | same | same | same |
| Indicator, filled | `onSurfaceVariant` | `primary` | `error` | `onSurface` 38% |
| Outline | `outline` | `primary` | `error` | `onSurface` 12% |
| Label | `onSurfaceVariant` | `primary` | `error` | `onSurface` 38% |
| Text | `onSurface` | same | same | `onSurface` 38% |
| Leading icon, placeholder, prefix, suffix | `onSurfaceVariant` | same | same | 38% |
| Trailing icon, supporting text | `onSurfaceVariant` | same | `error` | `onSurface` 38% |
| Caret | — | `primary` | `error` | — |

`ExpressiveTextFieldColors` overrides any of them, one state at a time:

```swift
var colors = ExpressiveTextFieldColors()
colors.indicator.focused = .orange
colors.label.focused = .orange
colors.cursor = .orange
```

## Motion

| What moves | Spring |
| --- | --- |
| The label's place, size and line height, and the gap in the outline | `fastSpatial` |
| The indicator's thickness | `fastSpatial` |
| The colours of the label, the container and the indicator | `fastEffects` |
| The placeholder, coming in behind the label | `slowEffects` |
| The placeholder leaving, and the prefix and suffix | `fastEffects` |

They come from `\.expressiveMotion`, so a standard scheme settles without the overshoot. The label is
set again at every size on the way, where scaling it would leave the small one with the weight and
spacing of the large. Everything else changes colour at once, and so does a field that is disabled.

## Accessibility

The label, prefix, suffix and supporting text are read with the text they belong to, and not a second
time on their own: the first three as its name, the last as its hint. A placeholder is the hint of an
empty field, or the name of one that has no label. A label that is more than text names the field too,
and is left as an element of its own for the sake of what may be in it. Before iOS 18 and macOS 15 it
is only paired with the field, and the rest goes in the hint.

A field in error adds `errorMessage` to its name, "Invalid input" unless you say something better, and
says it aloud if the error appears while someone is typing. It is not drawn. If it should be seen, put
it in `supportingText` too.

The type follows Dynamic Type, and the field grows with it.

## What is not Android's

- A field is one line unless it is told otherwise, as SwiftUI's is. Compose's default grows with the text.
- There is no `InputTransformation`. Tidy the text in `onChange(of:)`. A `Binding` that does it as it is
  written to is not enough: the platform's field goes on showing what was typed until it loses the focus.
- The caret, the selection and its handles are the platform's, and iOS draws all three in one colour.
  Compose has a separate one for the selection.
- On iOS a line that is too long ends in an ellipsis until the field is focused, where Android cuts it
  off. A read-only field cuts it off too.
- The bullets of a hidden password are the platform's, which are larger. So is what happens when
  someone comes back to a hidden password: the first key they press replaces it, where Android adds to
  it.
- Tracking is the system font's own. Material's 0.5 is Roboto's.
- In a right-to-left layout the text starts at the right, whatever it is written in, from iOS 26. An
  earlier iOS puts Latin text at the left. The order of the characters is always the platform's: a
  suffix of ".00" stays that way round, and Compose shows it as "00.".
- In a field of several lines the Return key on the screen breaks the line. On a keyboard that is
  plugged in it ends editing, as it does in any SwiftUI `TextField`, where Android breaks the line.
- On the Mac the lines of a field of several are set closer than 24. The platform's field pays no heed
  to line spacing there.
- `ImageRenderer` cannot draw the platform's text field, so a picture of a field comes without what is typed
  in it.
- iOS 16 cannot give the focus to text that is not a field, so a read-only field there can be copied
  from but does not light up.
