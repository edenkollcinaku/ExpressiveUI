# Scrim

The dimming over a page while something lies on top of it.

![A page behind a scrim, with a panel over it, in light and dark](Images/scrim-overview.png)

```swift
ZStack(alignment: .bottom) {
    page
    ExpressiveScrim("Close player", isVisible: isPlayerOpen) { isPlayerOpen = false }
    if isPlayerOpen { player }
}
```

[Bottom sheets](BottomSheet.md), [side sheets](SideSheet.md), [drawers](NavigationDrawer.md), modal
[navigation rails](NavigationRail.md) and [dialogs](Dialog.md) bring their own, which is this one. It is for
what you lay over a page yourself.

It covers all the room it is given and runs on into the safe area. It is `scrim` at 32%, or the `color` you
give it, which then has its opacity in it.

## Coming and going

With `isVisible` it fades on the default effects spring, as a modal sheet's does. With `opacity` it is as
dark as it is told to be, from 0 to 1, for one that follows a finger:

```swift
ExpressiveScrim("Close", opacity: openness) { close() }
```

Fully faded out it is not there: touches reach the page, and VoiceOver does not find it.

## Touches

A tap runs the action. Without one the scrim only keeps touches from the page, as in Compose:

```swift
ExpressiveScrim(isVisible: isSaving)
```

`action: nil` makes it something to look at, and touches go through to the page.

## Accessibility

The label is what a tap does. VoiceOver reads it as a button, after everything that lies over the scrim.
Without a label, or with `action: nil`, it is not read at all. A modal part of the page has to be closed
some other way then, so give it a button of its own.
