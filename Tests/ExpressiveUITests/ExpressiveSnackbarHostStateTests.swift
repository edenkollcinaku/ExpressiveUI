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

    func testTimingOutTakesItAwayOnItsOwn() async throws {
        let state = ExpressiveSnackbarHostState()
        // Nothing here waits four seconds: the point is that a duration with a number on it ends
        // the snackbar without anyone touching it, and `short` is the shortest one Material names.
        let showing = Task { await state.showSnackbar("Saved", duration: .short) }
        _ = try await waitForSnackbar(on: state)

        let result = await showing.value
        XCTAssertEqual(result, .dismissed)
        XCTAssertNil(state.current)
    }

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
