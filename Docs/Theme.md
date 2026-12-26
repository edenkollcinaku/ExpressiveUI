# Theme

Five things every component reads from the environment, each set once near the root: colours, motion,
type, corners, and how a control answers a finger.

```swift
ContentView()
    .expressiveColors(colors)
    .expressiveMotion(.standard)
    .expressiveTypography(.init().fontName("Figtree"))
    .expressiveCorners(.init(medium: 8))
```

None of them is required. Without any, components draw in Material's baseline scheme for the colour
scheme in effect, in the system font, on the expressive springs.

## Colour

`ExpressiveColors` is Material's whole scheme, role for role. Start from the baseline and change what
is yours, so that every role you do not touch is still right in the dark:

```swift
@Environment(\.colorScheme) private var scheme

private var colors: ExpressiveColors {
    var colors = ExpressiveColors.baseline(for: scheme)
    colors.primary = brand(scheme)
    colors.onPrimary = onBrand(scheme)
    return colors
}
```

`contentColor(for:)` answers what is legible on a role — `onPrimary` for `primary`. `expressiveLight`
is the light scheme Compose's `MaterialExpressiveTheme` uses: the baseline, with the content on its
containers lifted to read as the accent rather than as black.

### From one colour

![Three seeds and the light and dark schemes they make](Images/dynamic-color-overview.png)

```swift
ContentView()
    .expressiveColors(ExpressiveColors(seed: brand, scheme: scheme))
```

What Android does with a wallpaper, done with a brand colour. The seed gives its hue, every role is a
tone from five palettes of that hue, and tone is what contrast is made of, so any seed comes out
readable in the light and in the dark. `primary` is seldom the seed itself for the same reason; set
it afterwards if the exact colour has to appear.

| Palette | Hue | Chroma |
| --- | --- | --- |
| Primary | the seed's | 36 |
| Secondary | the seed's | 16 |
| Tertiary | 60° further round | 24 |
| Neutral | the seed's | 6 |
| Neutral variant | the seed's | 8 |

That is Android's *tonal spot*, as Android 12 to 15 make it. Android 16 moved the chromas and the
tones a little, so a newer phone's own scheme is close to this one but not equal to it. The error
roles stay as they are, as they do in Compose.

## Motion

Six springs, named by role. Anything that moves takes a *spatial* one, and anything that only changes
colour takes an *effects* one, which is critically damped and much faster.

| | Expressive | Standard |
| --- | --- | --- |
| Default spatial | 0.8, 380 | 0.9, 700 |
| Fast spatial | 0.6, 800 | 0.9, 1400 |
| Slow spatial | 0.8, 200 | 0.9, 300 |
| Default effects | 1, 1600 | the same |
| Fast effects | 1, 3800 | the same |
| Slow effects | 1, 800 | the same |

Each is a damping ratio and a stiffness, as `ExpressiveMotionTokens` and `StandardMotionTokens` give
them.

`.expressive` is the default here and in `MaterialExpressiveTheme`. A plain `MaterialTheme` runs on
`.standard`, and so do most Android apps, so that is the one to choose for an app that has to feel
the same on both: it arrives sooner and settles without a visible bounce.

In a view of your own, read the scheme rather than naming a spring:

```swift
@Environment(\.expressiveMotion) private var motion

shape.animation(motion.fastSpatial, value: isPressed)
```

`ExpressiveEasing` and `ExpressiveDuration` are the curves and the duration scale, for the few
movements Material times instead.

## Type

Fifteen roles and an emphasised version of each, as `ExpressiveTypography`. A role sets the font and
the line it sits on, and follows Dynamic Type as Android's `sp` follows the reader's font size:

```swift
Text("Reminders").expressiveTextStyle(\.titleLarge)
```

`fontName(_:brand:)` draws the whole scale in a typeface of yours. Material's tracking is applied then
and only then. It is Roboto's, and the system font already spaces itself to the same width without it.

## Corners

`ExpressiveCornerScale` is the scale, from `extraSmall` at 4 to `extraExtraLarge` at 48. A corner is
either a length or a share of the shorter side, and `ExpressiveCornerShape` animates between any two,
which is how a pill becomes a rounded square under a finger:

```swift
ExpressiveCornerShape(isPressed ? .points(8) : .full)
```

## State layers

`expressiveStateLayer(_:in:isPressed:)` is Compose's `ripple()`, for a control of your own. The ripple
starts where the finger landed and is Android's own, to the millisecond, less the sparkle its shader
adds on top. Hover, focus and drag tint the whole shape:

| State | Opacity |
| --- | --- |
| Hovered | 8% |
| Focused | 10% |
| Pressed | 10% |
| Dragged | 16% |

`expressiveFocusIndication(.insetRing)` replaces the focus tint with two rings inside the edge, which
are easier to find.

## Touch targets

A control drawn smaller than 48pt still takes up 48pt, and all of it can be tapped. It is part of the
layout, as in Compose: two 40pt buttons stacked with no spacing are 8pt apart. Lay controls out at
the size they are drawn with `expressiveMinimumInteractiveSize(0)`.

## Elevation

Five levels of shadow, fitted to what a phone draws rather than to the values Material publishes for
the web, which are about twice as heavy. See `ExpressiveElevation`.
