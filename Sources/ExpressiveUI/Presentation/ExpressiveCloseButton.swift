import SwiftUI

/// The cross that sends something away: a snackbar's, a full-screen dialog's. A standard icon button,
/// with a 24pt icon on a 40pt circle inside the 48pt it takes up.
struct ExpressiveCloseButton: View {
    let label: LocalizedStringKey
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
        }
        .buttonStyle(
            ExpressivePressStyle { icon, isPressed in
                icon
                    // The cross of `Icons.Filled.Close` is 14 across its 24. The symbol's is wider.
                    .expressiveIconSize(20, weight: .medium)
                    .foregroundStyle(color)
                    .frame(width: 40, height: 40)
                    .expressiveStateLayer(color, in: ExpressiveCornerShape(.full), isPressed: isPressed)
                    .expressiveInteractiveSize()
            }
        )
        .accessibilityLabel(Text(label))
    }
}
