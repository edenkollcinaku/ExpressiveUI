import SwiftUI

/// Calls back once a frame with the time since it was started: Compose's `withFrameNanos`.
///
/// The first frame is at zero, so a movement is drawn where it starts before it goes anywhere.
@MainActor
class ExpressiveFrameClock {
    private var onFrame: ((TimeInterval) -> Void)?
    private var start: TimeInterval?
    private var ticker: Ticker?

    func start(_ onFrame: @escaping (TimeInterval) -> Void) {
        stop()
        self.onFrame = onFrame
        ticker = Ticker { [weak self] now in
            // Whoever started it may be gone without having stopped it.
            guard let self else { return false }
            let start = self.start ?? now
            self.start = start
            self.onFrame?(now - start)
            return true
        }
    }

    func stop() {
        ticker?.stop()
        ticker = nil
        onFrame = nil
        start = nil
    }
}

#if canImport(UIKit)
/// The display link holds on to its target until it is invalidated, so the target is not the clock.
@MainActor
private final class Ticker: NSObject {
    private let onTick: (TimeInterval) -> Bool
    private var link: CADisplayLink?

    init(onTick: @escaping (TimeInterval) -> Bool) {
        self.onTick = onTick
        super.init()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        if !onTick(link.targetTimestamp) { stop() }
    }

    func stop() {
        link?.invalidate()
        link = nil
    }
}
#else
/// A display link for a view needs macOS 14, and these movements belong to no view in particular.
@MainActor
private final class Ticker {
    private var timer: Timer?

    init(onTick: @escaping (TimeInterval) -> Bool) {
        let timer = Timer(timeInterval: 1 / 120, repeats: true) { timer in
            if !MainActor.assumeIsolated({ onTick(ProcessInfo.processInfo.systemUptime) }) { timer.invalidate() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}
#endif
