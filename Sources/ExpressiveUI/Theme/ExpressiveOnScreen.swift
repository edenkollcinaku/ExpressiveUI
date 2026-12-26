import SwiftUI

/// Holds a platform view back until the view around it is on a screen.
///
/// `ImageRenderer` and WidgetKit draw a yellow warning sign where a platform view would be, and the
/// ones in this library have nothing to show: they follow a finger, or say where an anchor is. A
/// picture is taken in the same turn of the main queue that its views appear in, and a widget's views
/// never get another, so what comes a turn later is in neither.
///
/// A renderer that is kept and asked again later has given its views that turn, and does draw the sign.
struct ExpressiveOnScreen<Content: View>: View {
    @State private var isOnScreen = false
    @ViewBuilder let content: Content

    var body: some View {
        if isOnScreen {
            content
        } else {
            Color.clear
                .allowsHitTesting(false)
                .onAppear { DispatchQueue.main.async { isOnScreen = true } }
        }
    }
}
