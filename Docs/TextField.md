# Text field

Material 3's `TextField` and `OutlinedTextField`, and the two that take a password.

![A filled and an outlined field, empty and focused, in light and dark](Images/text-field-overview.png)

```swift
ExpressiveTextField("Email", text: $email)

ExpressiveTextField(
    "Email", text: $email, variant: .outlined, supportingText: "We never share it",
    leadingIcon: { Image(systemName: "envelope") }
)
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

## Formatted text

![A card number in fours, a phone number and an amount](Images/text-field-output.png)

```swift
extension ExpressiveOutputTransformation {
    static var cardNumber: Self {
        Self { text in
            for index in [4, 9, 14] where text.count > index { text.insert(" ", at: index) }
        }
    }
}

ExpressiveTextField("Card number", text: $number, outputTransformation: .cardNumber)
```

`outputTransformation` is Compose's. The binding keeps what was typed, "12345678", and the field shows
"1234 5678". The transformation is given the text each time and inserts, deletes and replaces in it;
positions count characters, from 0. It is best kept to a pure function of the text, and to adding things:
what it takes away cannot be reached with the caret.

- Typing, pasting and deleting are done to the text that is held, wherever the caret is, and the caret
  ends up behind what was typed.
- Deleting from behind a space that is only shown steps over it and deletes nothing. The next one deletes
  the digit in front.
- The caret does not go inside what was inserted, so it crosses ") " in one step.
- An input method is left to finish before the text is formatted, unless the app changes the text meanwhile.
- Undo and redo bring back what was held along with what was shown.
- The label makes way for what is shown, and that is also what is copied and what VoiceOver reads.

Where Android has an `InputTransformation`, use a binding that tidies what it is given:

```swift
ExpressiveTextField(
    "Card number",
    text: Binding { number } set: { number = String($0.filter(\.isNumber).prefix(16)) },
    outputTransformation: .cardNumber
)
```

A space pasted along with a number is then not held, and shown only where the transformation puts one.

## The selection

```swift
@State private var name = "Untitled"
@State private var selection: TextSelection?
@FocusState private var isFocused: Bool

ExpressiveTextField("Name", text: $name)
    .selection($selection)
    .focused($isFocused)
    .onChange(of: isFocused) {
        if isFocused { selection = TextSelection(range: name.startIndex..<name.endIndex) }
    }
```

This is `TextFieldState.selection`: it follows the caret and moves it. It takes SwiftUI's `TextSelection`,
so it starts with iOS 18 and macOS 15. In a field with an `outputTransformation` it counts in the text of
the binding, as it does on Android.

Set it in a field that has the focus. When a field gets the focus the platform puts the caret somewhere itself,
and whatever was selected before that is lost.

## An input of your own

![An amount, a date and a thicker line, in Material's decoration](Images/text-field-decoration.png)

`ExpressiveTextFieldDecoration` is `TextFieldDefaults.decorator`: everything around the text, for an input
that is not text. `isEmpty` says whether the label may lie over it.

```swift
ExpressiveTextFieldDecoration(isEmpty: amount == nil) {
    TextField(value: $amount, format: .number) { EmptyView() }
} label: {
    Text("Amount")
} suffix: {
    Text(verbatim: "€")
}
```

The input gets Material's type, colours, caret and place on the line, and the container grows with one that is
taller than a line. The decoration follows its focus, and focuses it on a tap anywhere on the field.

Something that never has the keyboard says itself when the field should look focused:

```swift
Button { isChoosing = true } label: {
    ExpressiveTextFieldDecoration(isEmpty: date == nil, isFocused: isChoosing, variant: .outlined) {
        Text(date.map { $0.formatted(date: .long, time: .omitted) } ?? "")
    } label: {
        Text("Date of birth")
    } trailingIcon: {
        Image(systemName: "calendar")
    }
}
.buttonStyle(.borderless)
```

It takes the rest of what a text field does, and `indicatorThickness` and `focusedIndicatorThickness`, which
are what Google's samples open up `Container` for. They thicken the line of a filled field and the border
of an outlined one.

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

Around an input of your own it is the same if that is a `TextField`, a `SecureField` or a `TextEditor`, so leave
its own title empty. Anything else is read as it is, a row of chips one by one, and the words around it are read
where they stand. The label is then what says `errorMessage`. A field among other things in there needs an
`accessibilityLabel` of its own.

The type follows Dynamic Type, and the field grows with it.

## What is not Android's

- A field is one line unless it is told otherwise, as SwiftUI's is. Compose's default grows with the text.
- There is no `InputTransformation`. Tidy the text in `onChange(of:)`. A `Binding` that does it as it is
  written to is not enough, unless the field has an `outputTransformation`: the platform's field goes on
  showing what was typed until it loses the focus.
- An `outputTransformation` can change the text but not its style: `addStyle` has no counterpart. A SwiftUI
  `TextField` shows plain text and nothing else.
- Before iOS 18 and macOS 15 the caret can be put inside something that was inserted, between the ")" and the
  space of a phone number. What is typed there still ends up in the right place.
- Without the focus a field draws no selection, and it does not keep one that was set from code until it has the
  focus. Android does both. A read-only field can be selected by hand, but has no selection to bind to.
- `ExpressiveTextFieldDecoration` colours the text and the caret of its input. In Compose they are left to
  the `BasicTextField`. An outlined one with a label has the 8 above the border too, which Compose's
  decorator leaves to `OutlinedTextField`.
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
  suffix of ".00" stays that way round, and Compose shows it as "00.". A card number in fours is read from
  the left, and Compose starts it at the right: "5678 1234".
- In a field of several lines the Return key on the screen breaks the line. On a keyboard that is
  plugged in it ends editing, as it does in any SwiftUI `TextField`, where Android breaks the line.
- On the Mac the lines of a field of several are set closer than 24. The platform's field pays no heed
  to line spacing there.
- `ImageRenderer` cannot draw the platform's text field, so a picture of a field comes without what is typed
  in it.
- iOS 16 cannot give the focus to text that is not a field, so a read-only field there can be copied
  from but does not light up.
