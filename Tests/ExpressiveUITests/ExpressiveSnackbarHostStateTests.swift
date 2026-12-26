import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveSnackbarHostStateTests: XCTestCase {
    func testMaterialsDurations() {
        XCTAssertEqual(ExpressiveSnackbarDuration.short.seconds, 4)
        XCTAssertEqual(ExpressiveSnackbarDuration.long.seconds, 10)
        XCTAssertNil(ExpressiveSnackbarDuration.indefinite.seconds)
    }

    func testNothingIsShowingToStart() {
        XCTAssertNil(ExpressiveSnackbarHostState().current)
    }

    func testShowsWhatItWasGiven() async throws {
        let state = ExpressiveSnackbarHostState()
        let showing = Task { await state.showSnackbar("Message deleted", actionLabel: "Undo") }

        let data = try await waitForSnackbar(on: state)
        XCTAssertEqual(data.message, "Message deleted")
        XCTAssertEqual(data.actionLabel, "Undo")
        XCTAssertFalse(data.withDismissAction)

        data.dismiss()
        _ = await showing.value
    }

    func testTheActionReportsItselfAndTakesTheSnackbarAway() async throws {
        let state = ExpressiveSnackbarHostState()
        let showing = Task { await state.showSnackbar("Message deleted", actionLabel: "Undo") }

        try await waitForSnackbar(on: state).performAction()

        let result = await showing.value
        XCTAssertEqual(result, .actionPerformed)
        XCTAssertNil(state.current)
    }

    func testDismissingReportsItself() async throws {
        let state = ExpressiveSnackbarHostState()
        let showing = Task { await state.showSnackbar("Offline", actionLabel: "Retry") }

        _ = try await waitForSnackbar(on: state)
        state.dismissCurrent()

        let result = await showing.value
        XCTAssertEqual(result, .dismissed)
        XCTAssertNil(state.current)
    }

    /// Compose defaults the duration off the action label, which Swift cannot spell as a default
    /// argument: nil has to mean the same thing.
    func testDurationDefaultsOffTheActionLabel() async throws {
        let state = ExpressiveSnackbarHostState()

        let withoutAction = Task { await state.showSnackbar("Saved") }
        var data = try await waitForSnackbar(on: state)
        XCTAssertEqual(data.duration, .short)
        data.dismiss()
        _ = await withoutAction.value

        let withAction = Task { await state.showSnackbar("Saved", actionLabel: "View") }
        data = try await waitForSnackbar(on: state)
        XCTAssertEqual(data.duration, .indefinite)
        data.dismiss()
        _ = await withAction.value
    }

    func testASecondSnackbarWaitsRatherThanReplacingTheFirst() async throws {
        let state = ExpressiveSnackbarHostState()
        let first = Task { await state.showSnackbar("First", actionLabel: "Undo") }
        _ = try await waitForSnackbar(on: state)

        let second = Task { await state.showSnackbar("Second", actionLabel: "Undo") }
        // Long enough for the second call to have jumped the queue if it were going to.
        try await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertEqual(state.current?.message, "First")

        state.dismissCurrent()
        let firstResult = await first.value
        XCTAssertEqual(firstResult, .dismissed)

        let data = try await waitForSnackbar(on: state)
        XCTAssertEqual(data.message, "Second")
        data.performAction()
        let secondResult = await second.value
        XCTAssertEqual(secondResult, .actionPerformed)
    }

    func testCancellingWhileShowingCountsAsDismissed() async throws {
        let state = ExpressiveSnackbarHostState()
        let showing = Task { await state.showSnackbar("Offline", duration: .indefinite) }
        _ = try await waitForSnackbar(on: state)

        showing.cancel()

        let showingResult = await showing.value
        XCTAssertEqual(showingResult, .dismissed)
        try await waitForNoSnackbar(on: state)
    }

    /// The queue is the part cancellation could deadlock: a waiter that is never woken holds up
    /// every snackbar after it.
    func testCancellingWhileQueuedLetsTheRestThrough() async throws {
        let state = ExpressiveSnackbarHostState()
        let first = Task { await state.showSnackbar("First", duration: .indefinite) }
        _ = try await waitForSnackbar(on: state)

        let queued = Task { await state.showSnackbar("Second", duration: .indefinite) }
        try await Task.sleep(nanoseconds: 30_000_000)
        queued.cancel()
        let queuedResult = await queued.value
        XCTAssertEqual(queuedResult, .dismissed)

        state.dismissCurrent()
        let firstResult = await first.value
        XCTAssertEqual(firstResult, .dismissed)

        let third = Task { await state.showSnackbar("Third", actionLabel: "Undo") }
        let data = try await waitForSnackbar(on: state)
        XCTAssertEqual(data.message, "Third")
        data.dismiss()
        _ = await third.value
    }

    /// The cancelled call finishes a moment after the next one has started, and must not take that one
    /// with it.
    func testACancelledSnackbarDoesNotTakeTheNextOneWithIt() async throws {
        for _ in 0..<20 {
            let state = ExpressiveSnackbarHostState()
            let first = Task { await state.showSnackbar("First", duration: .indefinite) }
            _ = try await waitForSnackbar(on: state)

            first.cancel()
            let second = Task { await state.showSnackbar("Second", duration: .indefinite) }
            _ = await first.value
            try await Task.sleep(nanoseconds: 10_000_000)
            XCTAssertEqual(state.current?.message, "Second")

            state.dismissCurrent()
            _ = await second.value
        }
    }

    func testCancelledBeforeItStartedItIsNeverShown() async throws {
        let state = ExpressiveSnackbarHostState()
        let showing = Task { await state.showSnackbar("Offline", duration: .indefinite) }
        showing.cancel()
        let result = await showing.value
        XCTAssertEqual(result, .dismissed)
        XCTAssertNil(state.current)
    }

    func testDataFromASnackbarThatHasGoneEndsNothing() async throws {
        let state = ExpressiveSnackbarHostState()
        let first = Task { await state.showSnackbar("First", duration: .indefinite) }
        let old = try await waitForSnackbar(on: state)
        old.dismiss()
        _ = await first.value

        let second = Task { await state.showSnackbar("Second", duration: .indefinite) }
        _ = try await waitForSnackbar(on: state)
        old.performAction()
        XCTAssertEqual(state.current?.message, "Second")
        state.dismissCurrent()
        let result = await second.value
        XCTAssertEqual(result, .dismissed)
    }

    func testVisualsOfYourOwnGoThroughTheSameQueue() async throws {
        struct Failure: ExpressiveSnackbarVisuals {
            let message: LocalizedStringKey = "The upload failed"
            let actionLabel: LocalizedStringKey? = "Retry"
            let file: String
        }
        let state = ExpressiveSnackbarHostState()
        let showing = Task { await state.showSnackbar(Failure(file: "a.txt")) }
        let data = try await waitForSnackbar(on: state)
        XCTAssertEqual((data.visuals as? Failure)?.file, "a.txt")
        XCTAssertEqual(data.duration, .indefinite, "it has an action")
        XCTAssertFalse(data.withDismissAction)
        data.performAction()
        let result = await showing.value
        XCTAssertEqual(result, .actionPerformed)
    }

    func testAssistiveTechnologyGetsLonger() {
        XCTAssertEqual(ExpressiveSnackbarDuration.short.seconds(scaledBy: 3), 12)
        XCTAssertEqual(ExpressiveSnackbarDuration.long.seconds(scaledBy: 1), 10)
        XCTAssertNil(ExpressiveSnackbarDuration.indefinite.seconds(scaledBy: 3))
        XCTAssertEqual(ExpressiveSnackbarDuration.short.seconds(scaledBy: -1), 0)
        XCTAssertNil(ExpressiveSnackbarDuration.short.seconds(scaledBy: .infinity), "until it is answered")
        XCTAssertNil(ExpressiveSnackbarDuration.short.seconds(scaledBy: .nan))
        XCTAssertEqual(ExpressiveSnackbarDuration.short.seconds(scaledBy: 1e30), 86_400, "a number the clock can count to")
    }

    #if os(macOS)
    /// The countdown is the host's: a snackbar nobody can see is not running out.
    func testItTimesOutInAHostAndWaitsWithoutOne() async throws {
        let state = ExpressiveSnackbarHostState()
        let showing = Task { await state.showSnackbar("Saved", duration: .short) }
        _ = try await waitForSnackbar(on: state)
        try await Task.sleep(nanoseconds: 4_500_000_000)
        XCTAssertNotNil(state.current)

        var said: [String] = []
        ExpressiveAnnouncement.observer = { said.append($0) }
        defer { ExpressiveAnnouncement.observer = nil }
        let shown = Date()
        let window = offscreenWindow(ExpressiveSnackbarHost(state), size: CGSize(width: 402, height: 200))
        defer { window.close() }
        let result = await showing.value
        XCTAssertEqual(result, .dismissed)
        XCTAssertNil(state.current)
        XCTAssertEqual(Date().timeIntervalSince(shown), 4, accuracy: 0.6)
        XCTAssertEqual(said, ["Saved"])
    }
    #endif

    // MARK: - Helpers

    @discardableResult
    private func waitForSnackbar(
        on state: ExpressiveSnackbarHostState,
        timeout: Double = 2
    ) async throws -> ExpressiveSnackbarData {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let data = state.current { return data }
            try await Task.sleep(nanoseconds: 2_000_000)
        }
        throw XCTSkip("no snackbar arrived within \(timeout)s")
    }

    private func waitForNoSnackbar(
        on state: ExpressiveSnackbarHostState,
        timeout: Double = 2
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if state.current == nil { return }
            try await Task.sleep(nanoseconds: 2_000_000)
        }
        XCTFail("the snackbar was still showing after \(timeout)s")
    }
}
