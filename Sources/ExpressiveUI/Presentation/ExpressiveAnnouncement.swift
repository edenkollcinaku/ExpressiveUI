import SwiftUI

/// Speaks for something that has just appeared by itself, which is what a live region does on
/// Android. VoiceOver is where it was a moment ago, and would otherwise say nothing about it.
@MainActor
enum ExpressiveAnnouncement {
    /// Told of every announcement, for tests: there is no asking the system what it said.
    static var observer: ((String) -> Void)?

    /// - Parameters:
    ///   - texts: Read one after another. Resolved in `environment`, so that the words are the ones on
    ///     screen.
    ///   - interrupts: `LiveRegionMode.Assertive` rather than `Polite`.
    static func post(_ texts: [Text], in environment: EnvironmentValues, interrupts: Bool) {
        let words = texts.map { $0._resolveText(in: environment) }.filter { !$0.isEmpty }.joined(separator: ", ")
        post(words, interrupts: interrupts)
    }

    static func post(_ words: String, interrupts: Bool) {
        guard !words.isEmpty else { return }
        observer?(words)
        speak(words, interrupts: interrupts)
    }

    #if canImport(UIKit)
    private static func speak(_ words: String, interrupts: Bool) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        let announcement = NSMutableAttributedString(string: words)
        if #available(iOS 17, *) {
            let priority: UIAccessibilityPriority = interrupts ? .high : .default
            announcement.addAttribute(
                .accessibilitySpeechAnnouncementPriority, value: priority,
                range: NSRange(location: 0, length: announcement.length)
            )
        }
        // The appearance itself makes VoiceOver look at the screen again, and what is said while it
        // does so is lost.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            UIAccessibility.post(notification: .announcement, argument: announcement)
        }
    }
    #else
    private static func speak(_ words: String, interrupts: Bool) {
        guard let window = NSApp?.mainWindow else { return }
        let priority: NSAccessibilityPriorityLevel = interrupts ? .high : .medium
        NSAccessibility.post(
            element: window, notification: .announcementRequested,
            userInfo: [.announcement: words, .priority: priority.rawValue]
        )
    }
    #endif
}
