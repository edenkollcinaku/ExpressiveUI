# ExpressiveUI

<a href="https://www.buymeacoffee.com/pixel.al"><img src="https://img.buymeacoffee.com/button-api/?text=Buy%20me%20a%20coffee&emoji=%E2%98%95&slug=pixel.al&button_colour=FFDD00&font_colour=000000&font_family=Inter&outline_colour=000000&coffee_colour=ffffff" alt="Buy me a coffee" height="40" /></a>

![Buttons, pickers, lists, sliders, bars and more of ExpressiveUI's components, light and dark](Docs/Images/showcase.png)

Material 3 Expressive components for SwiftUI, built from the spec's own design tokens.

SwiftUI's stock controls are UIKit's controls. Material 3 names different geometry, different
colour roles, and different motion for the same idea — a Material switch is not a tinted
`Toggle`. ExpressiveUI implements those controls properly, one at a time, with each measurement
traced back to the token it comes from rather than eyeballed from a screenshot.

It began in a shipping app. The components that came after it are compared side by side with Compose's
own where there is one: their size, their colours and how they move. The adaptive layouts are not yet.
They follow a description of Compose's.

> Not affiliated with or endorsed by Google. "Material Design" is Google's trademark; this is an
> independent SwiftUI implementation of the publicly documented specification.

## Install

```swift
.package(url: "https://github.com/edenkollcinaku/ExpressiveUI.git", from: "1.0.0-beta.1")
```

This is a beta. `from: "0.7.0"` stays on the last version before it.

Supports iOS 26 and above, and macOS 26 and above. The package still builds for as far back as iOS 16 and
macOS 13, but it is not tested there.

## Use

```swift
import ExpressiveUI

Toggle("Reminders", isOn: $remindersOn)
    .toggleStyle(.expressive)
```

That renders with Material 3's baseline scheme. To use your own palette, map it onto
`ExpressiveColors` once near the root:

```swift
struct RootView: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ContentView()
            .expressiveColors(colors)
    }

    private var colors: ExpressiveColors {
        var colors = ExpressiveColors.baseline(for: scheme)
        colors.primary = brand(scheme)
        colors.onPrimary = onBrand(scheme)
        return colors
    }
}
```

Components read the set from the environment, so styling is one call and never per-component.

Motion, type and corners come from the same place. The six springs are Material's expressive ones
until you ask for the standard ones, which is what a plain `MaterialTheme` runs on:

```swift
ContentView()
    .expressiveMotion(.standard)
```

[Docs/Theme.md](Docs/Theme.md) covers all of it.

## Components

| Component | Style | Docs |
| --- | --- | --- |
| Button | `.buttonStyle(.expressive)` | [Docs/Button.md](Docs/Button.md) |
| Toggle button | `.toggleStyle(.expressiveButton)` | [Docs/ToggleButton.md](Docs/ToggleButton.md) |
| Icon button | `.buttonStyle(.expressiveIcon)` | [Docs/IconButton.md](Docs/IconButton.md) |
| Icon toggle button | `.toggleStyle(.expressiveIcon)` | [Docs/IconButton.md](Docs/IconButton.md#icon-toggle-buttons) |
| Surface | `ExpressiveSurface` | [Docs/Surface.md](Docs/Surface.md) |
| Scrim | `ExpressiveScrim` | [Docs/Scrim.md](Docs/Scrim.md) |
| Card | `ExpressiveCard` | [Docs/Card.md](Docs/Card.md) |
| Lists | `ExpressiveListItem`, `ExpressiveSegmentedList`, `ExpressiveExpandableListItem` | [Docs/ListItem.md](Docs/ListItem.md) |
| Swipe to dismiss | `ExpressiveSwipeToDismissBox` | [Docs/SwipeToDismiss.md](Docs/SwipeToDismiss.md) |
| Divider | `ExpressiveDivider` | [Docs/Divider.md](Docs/Divider.md) |
| Badge | `.expressiveBadge(_:)` | [Docs/Badge.md](Docs/Badge.md) |
| Chips | `ExpressiveAssistChip`, `ExpressiveFilterChip`, `ExpressiveInputChip`, `ExpressiveSuggestionChip` | [Docs/Chip.md](Docs/Chip.md) |
| Carousel | `ExpressiveCarousel` | [Docs/Carousel.md](Docs/Carousel.md) |
| Shapes | `ExpressiveMaterialShapes`, `ExpressiveRoundedPolygon`, `ExpressiveMorph` | [Docs/Shapes.md](Docs/Shapes.md) |
| Switch | `.toggleStyle(.expressive)` | [Docs/Switch.md](Docs/Switch.md) |
| Checkbox | `.toggleStyle(.expressiveCheckbox)`, `ExpressiveTriStateCheckbox` | [Docs/Checkbox.md](Docs/Checkbox.md) |
| Radio button | `ExpressiveRadioGroup`, `ExpressiveRadioButton` | [Docs/RadioButton.md](Docs/RadioButton.md) |
| FAB | `.buttonStyle(.expressiveFAB)`, `ExpressiveToggleFAB` | [Docs/FAB.md](Docs/FAB.md) |
| Extended FAB | `.buttonStyle(.expressiveExtendedFAB)` | [Docs/ExtendedFAB.md](Docs/ExtendedFAB.md) |
| FAB menu | `ExpressiveFABMenu` | [Docs/FABMenu.md](Docs/FABMenu.md) |
| Button group | `ExpressiveButtonGroup`, `ExpressiveConnectedButtonGroup` | [Docs/ButtonGroup.md](Docs/ButtonGroup.md) |
| Segmented buttons | `ExpressiveSegmentedButtons` | [Docs/SegmentedButtons.md](Docs/SegmentedButtons.md) |
| Split button | `ExpressiveSplitButton` | [Docs/SplitButton.md](Docs/SplitButton.md) |
| Menu | `ExpressiveMenu` | [Docs/Menu.md](Docs/Menu.md) |
| Dropdown menu | `ExpressiveDropdownMenu` | [Docs/DropdownMenu.md](Docs/DropdownMenu.md) |
| Dropdown field | `ExpressiveDropdownField` | [Docs/DropdownField.md](Docs/DropdownField.md) |
| Navigation bar | `ExpressiveNavigationBar` | [Docs/NavigationBar.md](Docs/NavigationBar.md) |
| Short navigation bar | `ExpressiveShortNavigationBar` | [Docs/ShortNavigationBar.md](Docs/ShortNavigationBar.md) |
| Navigation rail | `ExpressiveNavigationRail`, `ExpressiveWideNavigationRail`, `ExpressiveModalWideNavigationRail` | [Docs/NavigationRail.md](Docs/NavigationRail.md) |
| Navigation drawer | `ExpressiveModalNavigationDrawer`, `ExpressiveDismissibleNavigationDrawer`, `ExpressivePermanentNavigationDrawer` | [Docs/NavigationDrawer.md](Docs/NavigationDrawer.md) |
| Tabs | `ExpressiveTabRow`, `ExpressiveTab` | [Docs/Tabs.md](Docs/Tabs.md) |
| Search | `ExpressiveSearchBar` | [Docs/Search.md](Docs/Search.md) |
| Search app bar | `ExpressiveSearchAppBar` | [Docs/Search.md](Docs/Search.md) |
| Toolbar | `ExpressiveDockedToolbar`, `ExpressiveFloatingToolbar`, `ExpressiveAppBarRow`, `ExpressiveAppBarColumn` | [Docs/Toolbar.md](Docs/Toolbar.md) |
| Top app bar | `ExpressiveTopAppBar` | [Docs/AppBar.md](Docs/AppBar.md) |
| Bottom app bar | `ExpressiveBottomAppBar` | [Docs/BottomAppBar.md](Docs/BottomAppBar.md) |
| Scaffold | `ExpressiveScaffold` | [Docs/Scaffold.md](Docs/Scaffold.md) |
| Adaptive layouts | `ExpressiveListDetailScaffold`, `ExpressiveSupportingPaneScaffold`, `.expressiveWindowSizeClass()` | [Docs/AdaptiveLayouts.md](Docs/AdaptiveLayouts.md) |
| Navigation suite | `ExpressiveNavigationSuiteScaffold` | [Docs/AdaptiveLayouts.md](Docs/AdaptiveLayouts.md#navigation-suite) |
| Dialogs | `.expressiveAlert`, `.expressiveDialog`, `.expressiveFullScreenDialog` | [Docs/Dialog.md](Docs/Dialog.md) |
| Bottom sheet | `.expressiveBottomSheet`, `ExpressiveBottomSheetScaffold` | [Docs/BottomSheet.md](Docs/BottomSheet.md) |
| Side sheet | `.expressiveSideSheet` | [Docs/SideSheet.md](Docs/SideSheet.md) |
| Tooltips | `.expressiveTooltip`, `.expressiveRichTooltip` | [Docs/Tooltip.md](Docs/Tooltip.md) |
| Snackbar | `ExpressiveSnackbarHost`, `ExpressiveSnackbar` | [Docs/Snackbar.md](Docs/Snackbar.md) |
| Text field | `ExpressiveTextField`, `ExpressiveSecureField`, `ExpressiveTextFieldDecoration` | [Docs/TextField.md](Docs/TextField.md) |
| Date picker | `ExpressiveDatePicker`, `ExpressiveDateRangePicker`, `.expressiveDatePickerDialog` | [Docs/DatePicker.md](Docs/DatePicker.md) |
| Time picker | `ExpressiveTimePicker`, `ExpressiveTimeInput`, `ExpressiveTimeScroll`, `.expressiveTimePickerDialog` | [Docs/TimePicker.md](Docs/TimePicker.md) |
| Slider | `ExpressiveSlider`, `ExpressiveVerticalSlider`, `ExpressiveRangeSlider` | [Docs/Slider.md](Docs/Slider.md) |
| Scroll field | `ExpressiveScrollField` | [Docs/ScrollField.md](Docs/ScrollField.md) |
| Loading indicator | `ExpressiveLoadingIndicator` | [Docs/LoadingIndicator.md](Docs/LoadingIndicator.md) |
| Progress indicator, linear | `ExpressiveLinearProgressIndicator`, `ExpressiveLinearWavyProgressIndicator` | [Docs/LinearProgressIndicator.md](Docs/LinearProgressIndicator.md) |
| Progress indicator, circular | `ExpressiveCircularProgressIndicator`, `ExpressiveCircularWavyProgressIndicator` | [Docs/CircularProgressIndicator.md](Docs/CircularProgressIndicator.md) |
| Pull to refresh | `.expressivePullToRefresh` | [Docs/PullToRefresh.md](Docs/PullToRefresh.md) |
| Scrollbar | `.expressiveScrollbar()` | [Docs/Scrollbar.md](Docs/Scrollbar.md) |
| Transitions | `.expressiveContainerTransform`, `ExpressiveSharedAxis`, `ExpressiveFadeThrough` | [Docs/Transitions.md](Docs/Transitions.md) |
| Skeleton | `.expressiveSkeleton` | [Docs/Skeleton.md](Docs/Skeleton.md) |

![All thirty-five Material shapes](Docs/Images/shapes-overview.png)

![The five button variants, light and dark](Docs/Images/button-variants.png)

![The three carousel layouts, in light and dark](Docs/Images/carousel-overview.png)

![The switch off and on, in light and dark](Docs/Images/switch-overview.png)

![The FAB menu closed and open, in light and dark](Docs/Images/fab-menu-overview.png)

![A connected button group, light and dark](Docs/Images/connected-button-group-overview.png)

![A navigation bar, light and dark](Docs/Images/navigation-bar-overview.png)

![A snackbar, light and dark](Docs/Images/snackbar-overview.png)

![A search bar, empty, with a query, and disabled, light and dark](Docs/Images/search-overview.png)

![Docked and floating toolbars, light and dark](Docs/Images/toolbar-overview.png)

![Sliders at four values, stepped, and a range, light and dark](Docs/Images/slider-overview.png)

`ExpressiveColors` gains roles as they arrive. From 1.0 on, additions are minor versions and existing
initialiser calls keep compiling.

## Status

`1.0.0-beta.1`. The set of components is complete, and most of it is new. Until 1.0 a name, a parameter or a
colour role may still change where using them shows it should. They are `ToggleStyle`s, `ButtonStyle`s and
views, so your call sites stay ordinary SwiftUI.

## Licence

MIT for the Swift implementation. See [LICENSE](LICENSE).

Many of the components are ports of Google's own from Jetpack Compose, which are Apache-2.0, down to the
carousel's keyline maths and the shape builder. [NOTICE](NOTICE) names the files and carries the
attribution that licence asks for, and [LICENSE-APACHE-2.0](LICENSE-APACHE-2.0) is a copy of the
licence itself. Everywhere else the numbers come from the published design tokens, which are used
as specified rather than copied as code.
