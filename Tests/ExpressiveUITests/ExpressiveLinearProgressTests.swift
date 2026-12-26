import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveLinearProgressTests: XCTestCase {
    func testEasingRunsFromZeroToOne() {
        let easing = ExpressiveCubicBezier.emphasizedAccelerate
        XCTAssertEqual(easing(0), 0, accuracy: 0.0001)
        XCTAssertEqual(easing(1), 1, accuracy: 0.0001)
    }

    /// Emphasized-accelerate holds back before it goes: halfway through the time it is well short of
    /// halfway through the distance.
    func testEmphasizedAccelerateStartsSlowly() {
        let easing = ExpressiveCubicBezier.emphasizedAccelerate
        XCTAssertLessThan(easing(0.5), 0.25)
        XCTAssertGreaterThan(easing(0.9), 0.6)
    }

    func testEasingIsMonotonic() {
        let easing = ExpressiveCubicBezier.emphasizedAccelerate
        var previous = -1.0
        for step in 0...100 {
            let value = easing(Double(step) / 100)
            XCTAssertGreaterThanOrEqual(value, previous)
            previous = value
        }
    }

    /// A bar's tail can never overtake its head, at any point in the loop: that would draw a bar
    /// backwards.
    func testBarsAreNeverInverted() {
        for step in 0...350 {
            for bar in ExpressiveLinearProgressMotion.positions(at: Double(step) / 200).both {
                XCTAssertLessThanOrEqual(bar.from, bar.to)
                XCTAssertGreaterThanOrEqual(bar.from, 0)
                XCTAssertLessThanOrEqual(bar.to, 1)
            }
        }
    }

    func testTheLoopStartsWithAnEmptyTrackAndRepeats() {
        let start = ExpressiveLinearProgressMotion.positions(at: 0)
        XCTAssertEqual(start.first.to, 0)
        XCTAssertEqual(start.second.to, 0)
        XCTAssertEqual(start.track(gap: 0.02).count, 1, "one unbroken track")

        let cycle = ExpressiveLinearProgressMotion.cycle
        let now = ExpressiveLinearProgressMotion.positions(at: 0.4)
        let later = ExpressiveLinearProgressMotion.positions(at: 0.4 + cycle)
        XCTAssertEqual(now.first.from, later.first.from, accuracy: 0.0001)
        XCTAssertEqual(now.first.to, later.first.to, accuracy: 0.0001)
    }

    /// The track never runs under a bar, and never touches one: there is always the gap.
    func testTheTrackKeepsItsDistanceFromEveryBar() {
        let gap = 0.02
        for step in 0...350 {
            let positions = ExpressiveLinearProgressMotion.positions(at: Double(step) / 200)
            for piece in positions.track(gap: gap) where piece.to > piece.from {
                for bar in positions.both where bar.to > bar.from {
                    let clearance = max(piece.from - bar.to, bar.from - piece.to)
                    XCTAssertGreaterThanOrEqual(clearance, gap - 0.0001, "at step \(step)")
                }
            }
        }
    }

    // MARK: - The flat bar

    private func bar(_ width: CGFloat = 240, _ height: CGFloat = 4, cap: CGLineCap = .round) -> ExpressiveLinearBar {
        ExpressiveLinearBar(size: CGSize(width: width, height: height), lineCap: cap, gapSize: 4)
    }

    /// The caps are drawn past the ends of the lines, so 4 of gap to look at takes 8 between them.
    func testTheGapMakesRoomForTheCaps() {
        XCTAssertEqual(bar().gapFraction * 240, 8, accuracy: 0.0001)
        XCTAssertEqual(bar(cap: .butt).gapFraction * 240, 4, accuracy: 0.0001)
        // Taller than it is wide, a bar has no caps.
        XCTAssertEqual(bar(4, 10).cap, .butt)
    }

    func testTheGapOpensWithTheFirstOfTheProgress() {
        XCTAssertEqual(bar().track(after: 0)?.from, 0, "nothing done yet: the track is whole")
        XCTAssertEqual(bar().track(after: 0.01)?.from ?? 0, 0.02, accuracy: 0.0001)
        XCTAssertEqual(bar().track(after: 0.4)?.from ?? 0, 0.4 + 8 / 240, accuracy: 0.0001)
        XCTAssertNil(bar().track(after: 0.98), "no room left for a track")
        XCTAssertNil(bar().track(after: 1))
    }

    /// The bar ends a cap's width past its progress, and is kept inside the frame at both ends.
    func testTheLinesAreKeptInByTheirCaps() {
        XCTAssertNil(bar().line(from: 0, to: 0))
        XCTAssertEqual(bar().line(from: 0, to: 0.4)?.start, 2)
        XCTAssertEqual(bar().line(from: 0, to: 0.4)?.end ?? 0, 96, accuracy: 0.0001)
        XCTAssertEqual(bar().line(from: 0, to: 1)?.end, 238)
        XCTAssertEqual(bar().line(from: 0, to: 0.001)?.end, 2, "a dot, as soon as there is any progress")
        XCTAssertEqual(bar(cap: .butt).line(from: 0, to: 1)?.end, 240)
        XCTAssertNil(bar(0).line(from: 0, to: 1))
    }

    func testTheStopDotIsNoThickerThanTheBar() {
        XCTAssertEqual(bar().stop(size: 4), CGRect(x: 236, y: 0, width: 4, height: 4))
        XCTAssertEqual(bar().stop(size: 10).width, 4)
        XCTAssertEqual(bar().stop(size: 0).width, 0)
        // As far from the end as from the top, up to 6.
        XCTAssertEqual(bar(240, 10).stop(size: 4), CGRect(x: 233, y: 3, width: 4, height: 4))
        XCTAssertEqual(bar(240, 40).stop(size: 4).maxX, 234)
    }
}

/// What the bars look like once drawn, seen as grey levels along their middle.
@MainActor
final class ExpressiveLinearProgressDrawingTests: XCTestCase {
    private func row(_ indicator: some View, direction: LayoutDirection) throws -> [UInt8] {
        let page = indicator
            .frame(width: 200)
            .environment(\.layoutDirection, direction)
            .background(Color.white)
        let renderer = ImageRenderer(content: page)
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height)
        let context = try XCTUnwrap(CGContext(
            data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return Array(bytes[(image.height / 2 * image.width)...].prefix(image.width))
    }

    /// Right to left is left to right seen in a mirror: the bar, the gap, the track and the dot.
    func testRightToLeftIsAMirrorImage() throws {
        let flat = ExpressiveLinearProgressIndicator(progress: 0.25, color: .black, trackColor: .gray)
        let wavy = ExpressiveLinearWavyProgressIndicator(progress: 0.05, color: .black, trackColor: .gray)
        for (name, indicator) in [("flat", AnyView(flat)), ("wavy", AnyView(wavy))] {
            let forwards = try row(indicator, direction: .leftToRight)
            let backwards = try row(indicator, direction: .rightToLeft)
            XCTAssertEqual(forwards.count, 200, name)
            XCTAssertLessThan(forwards[5], 40, name)
            XCTAssertGreaterThan(forwards[100], 80, name)
            XCTAssertLessThan(forwards[198], 60, "\(name): the dot")
            for x in forwards.indices {
                XCTAssertEqual(Int(forwards[x]), Int(backwards[199 - x]), accuracy: 3, "\(name) at \(x)")
            }
        }
    }
}

final class ExpressiveProgressFractionTests: XCTestCase {
    func testAnythingCanBeAProgress() {
        XCTAssertEqual(Double.nan.progressFraction, 0)
        XCTAssertEqual((0.0 / 0.0).progressFraction, 0)
        XCTAssertEqual(Double.infinity.progressFraction, 1)
        XCTAssertEqual((-Double.infinity).progressFraction, 0)
        XCTAssertEqual((-0.2).progressFraction, 0)
        XCTAssertEqual(1.2.progressFraction, 1)
        XCTAssertEqual(0.4.progressFraction, 0.4)
    }

    /// 0.29 is 28.999 in binary, and must not be read out as 28. Nothing is called finished, or not
    /// begun, before it is.
    func testPercentagesAreRoundedAndKeepTheEndsForTheEnds() {
        XCTAssertEqual(0.29.progressPercent, 29)
        XCTAssertEqual(0.0.progressPercent, 0)
        XCTAssertEqual(0.001.progressPercent, 1)
        XCTAssertEqual(0.999.progressPercent, 99)
        XCTAssertEqual(1.0.progressPercent, 100)
        XCTAssertEqual(Double.nan.progressPercent, 0)
        XCTAssertEqual(7.0.progressPercent, 100)
    }
}

final class ExpressiveWavyProgressTests: XCTestCase {
    func testTheWaveIsFlatAtBothEnds() {
        for progress in [0, 0.1, 0.95, 1] {
            XCTAssertEqual(ExpressiveProgressDefaults.amplitude(at: progress), 0)
        }
        for progress in [0.11, 0.5, 0.94] {
            XCTAssertEqual(ExpressiveProgressDefaults.amplitude(at: progress), 1)
        }
    }

    /// Growing starts quickly and flattening starts slowly, both over half a second, and an
    /// indicator that comes on screen halfway is already waving.
    func testTheAmplitudeEasesToItsTarget() {
        let amplitude = ExpressiveWaveAmplitude()
        XCTAssertEqual(amplitude.value(for: 0, at: 0), 0)
        XCTAssertEqual(amplitude.value(for: 1, at: 1), 0)
        XCTAssertEqual(amplitude.value(for: 1, at: 1.1), ExpressiveEasing.standard(0.2), accuracy: 0.0001)
        XCTAssertEqual(amplitude.value(for: 1, at: 1.5), 1)
        XCTAssertEqual(amplitude.value(for: 0, at: 2), 1)
        XCTAssertEqual(
            amplitude.value(for: 0, at: 2.25), 1 - ExpressiveEasing.emphasizedAccelerate(0.5), accuracy: 0.0001
        )
        XCTAssertEqual(amplitude.value(for: 0, at: 2.6), 0)

        XCTAssertEqual(ExpressiveWaveAmplitude().value(for: 1, at: 0), 1)
    }

    /// A change that is under way finishes before the next begins, as in Compose.
    func testAnAmplitudeChangeIsNotInterrupted() {
        let amplitude = ExpressiveWaveAmplitude()
        _ = amplitude.value(for: 0, at: 0)
        _ = amplitude.value(for: 1, at: 0)
        XCTAssertEqual(amplitude.value(for: 0, at: 0.25), ExpressiveEasing.standard(0.5), accuracy: 0.0001)
        XCTAssertEqual(amplitude.value(for: 0, at: 0.5), 1, "it got there")
        XCTAssertLessThan(amplitude.value(for: 0, at: 0.9), 1, "and only then turned back")
    }

    /// The clock starts over when an indicator comes back on screen.
    func testAnAmplitudeSurvivesItsClockStartingOver() {
        let amplitude = ExpressiveWaveAmplitude()
        _ = amplitude.value(for: 0, at: 40)
        _ = amplitude.value(for: 1, at: 40)
        XCTAssertEqual(amplitude.value(for: 1, at: 0), 1)
    }

    func testTheWaveTravelsAtItsSpeed() {
        XCTAssertEqual(ExpressiveWavePhase().value(at: 0.25, speed: 40, over: 40), 0.25, accuracy: 0.0001)
        XCTAssertEqual(ExpressiveWavePhase().value(at: 1.25, speed: 80, over: 40), 0.5, accuracy: 0.0001)
        XCTAssertEqual(ExpressiveWavePhase().value(at: 3, speed: 0, over: 40), 0)
        XCTAssertEqual(ExpressiveWavePhase().value(at: 3, speed: -5, over: 40), 0)
        XCTAssertEqual(ExpressiveWavePhase().value(at: 3, speed: 5, over: 0), 0)
        XCTAssertEqual(ExpressiveWavePhase().value(at: 3, speed: .infinity, over: .infinity), 0)
    }

    /// A new speed carries on from where the wave is, and so does a clock that starts over. Only
    /// standing still puts it back.
    func testTheWaveDoesNotJumpWhenItsSpeedChanges() {
        let phase = ExpressiveWavePhase()
        XCTAssertEqual(phase.value(at: 0.5, speed: 40, over: 40), 0.5, accuracy: 0.0001)
        XCTAssertEqual(phase.value(at: 0.5, speed: 40, over: 40), 0.5, accuracy: 0.0001, "the same frame again")
        XCTAssertEqual(phase.value(at: 0.6, speed: 80, over: 40), 0.7, accuracy: 0.0001)
        XCTAssertEqual(phase.value(at: 0, speed: 80, over: 40), 0.7, accuracy: 0.0001)
        XCTAssertEqual(phase.value(at: 0.1, speed: 0, over: 40), 0)
        XCTAssertEqual(phase.value(at: 0.2, speed: 40, over: 40), 0.1, accuracy: 0.0001)
    }

    // MARK: - The linear wave

    /// 3 up and 3 down with the default 4pt stroke in a height of 10, so the stroke just fits.
    func testTheWaveFillsItsHeightAndNoMore() {
        let wave = ExpressiveLinearWave(height: 10, strokeWidth: 4, wavelength: 40)
        for shift: CGFloat in stride(from: 0, to: 40, by: 3.7) {
            let bounds = wave.path(from: 2, to: 238, shift: shift, amplitude: 1).boundingRect
            XCTAssertEqual(bounds.minY, 2, accuracy: 0.001)
            XCTAssertEqual(bounds.maxY, 8, accuracy: 0.001)
        }
        let half = wave.path(from: 2, to: 238, shift: 0, amplitude: 0.5).boundingRect
        XCTAssertEqual(half.height, 3, accuracy: 0.001)
        XCTAssertEqual(wave.path(from: 2, to: 238, shift: 0, amplitude: 0).boundingRect.height, 0)
    }

    /// The ends stay with the bar as the wave goes by, to within the bob that comes of measuring
    /// along the wave.
    func testTheEndsOfTheWaveStayPut() {
        let wave = ExpressiveLinearWave(height: 10, strokeWidth: 4, wavelength: 40)
        for shift: CGFloat in stride(from: 0, to: 40, by: 1) {
            let bounds = wave.path(from: 2, to: 120, shift: shift, amplitude: 1).boundingRect
            XCTAssertEqual(bounds.minX, 2, accuracy: 0.6)
            XCTAssertEqual(bounds.maxX, 120, accuracy: 0.6)
        }
    }

    func testAWaveWithNoLengthOrNoRoomIsALine() {
        for wavelength in [0, 0.001, -20, .infinity, .nan] {
            let still = ExpressiveLinearWave(height: 10, strokeWidth: 4, wavelength: wavelength)
            XCTAssertEqual(still.path(from: 2, to: 90, shift: 0, amplitude: 1).boundingRect.height, 0)
        }
        let tight = ExpressiveLinearWave(height: 4, strokeWidth: 4, wavelength: 40)
        XCTAssertEqual(tight.path(from: 2, to: 90, shift: 9, amplitude: 1).boundingRect.height, 0, accuracy: 0.0001)
        XCTAssertTrue(tight.path(from: 9, to: 9, shift: 0, amplitude: 1).isEmpty)
    }

    private func layout(_ fractions: (from: Double, to: Double)...) -> ExpressiveWavyBarLayout {
        ExpressiveWavyBarLayout(fractions: fractions, width: 240, capWidth: 2, gapSize: 4)
    }

    func testTheWavyTrackIsWholeUntilThereIsProgress() {
        XCTAssertEqual(layout((0, 0)).track.map(\.start), [2])
        XCTAssertEqual(layout((0, 0)).track.map(\.end), [238])
        XCTAssertTrue(layout((0, 0)).bars.isEmpty)

        let some = layout((0, 0.4))
        XCTAssertEqual(some.bars.first?.head ?? 0, 96, accuracy: 0.0001)
        XCTAssertEqual(some.track.first?.start ?? 0, 104, accuracy: 0.0001)
        XCTAssertEqual(layout((0, 1)).track.count, 0)
        XCTAssertEqual(layout((0, 1)).bars.first?.head, 238)
    }

    func testTheTrackGoesRoundBothIndeterminateBars() {
        let both = layout((0.6, 0.8), (0.1, 0.3))
        XCTAssertEqual(both.bars.count, 2)
        XCTAssertEqual(both.track.map(\.start).map { Double($0) }, [200, 80, 2])
        XCTAssertEqual(both.track.map(\.end).map { Double($0) }, [238, 136, 16])
        XCTAssertTrue(ExpressiveWavyBarLayout(fractions: [(0, 1)], width: 3, capWidth: 2, gapSize: 4).bars.isEmpty)
    }

    /// The dot makes way for the wave over the last of the bar.
    func testTheWavyStopDotShrinksAway() {
        let style = ExpressiveLinearWavyStyle(
            color: .red, trackColor: .blue,
            stroke: StrokeStyle(lineWidth: 4, lineCap: .round),
            trackStroke: StrokeStyle(lineWidth: 4, lineCap: .round),
            gapSize: 4, stopSize: 4, wavelength: 40, waveSpeed: 40, isMirrored: false
        )
        let size = CGSize(width: 240, height: 10)
        XCTAssertEqual(style.stop(after: 0.5, capWidth: 2, in: size), CGRect(x: 236, y: 3, width: 4, height: 4))
        XCTAssertEqual(style.stop(after: 0.985, capWidth: 2, in: size).width, 1.6, accuracy: 0.0001)
        XCTAssertEqual(style.stop(after: 1, capWidth: 2, in: size).width, 0)
    }

    // MARK: - The ring

    func testAWholeNumberOfCrestsGoesRound() {
        XCTAssertEqual(ExpressiveCircularWave.crests(radius: 22, wavelength: 15), 9)
        XCTAssertEqual(ExpressiveCircularWave.crests(radius: 4, wavelength: 15), 5, "never fewer than 5")
        XCTAssertEqual(ExpressiveCircularWave.crests(radius: 0, wavelength: 15), 5)
        XCTAssertEqual(ExpressiveCircularWave.crests(radius: 22, wavelength: 0), 5)
        XCTAssertEqual(ExpressiveCircularWave.crests(radius: 22, wavelength: .infinity), 5)
        XCTAssertEqual(ExpressiveCircularWave.crests(radius: 22, wavelength: .leastNonzeroMagnitude), 360)
    }

    /// The wave is inside the ring: with its stroke it reaches the edge of the frame and no further.
    func testTheCircularWaveStaysInItsFrame() {
        let wave = ExpressiveCircularWave(crests: 9)
        let size = CGSize(width: 48, height: 48)
        for amplitude in [0, 0.5, 1] {
            let outline = wave.outline(amplitude: amplitude, strokeWidth: 4, in: size)
            let bounds = outline.path(from: 0, to: outline.length).boundingRect
            XCTAssertGreaterThanOrEqual(bounds.minX, 1.99)
            XCTAssertLessThanOrEqual(bounds.maxX, 46.01)
            XCTAssertGreaterThanOrEqual(bounds.minY, 1.99)
            XCTAssertLessThanOrEqual(bounds.maxY, 46.01)
        }
        let ring = wave.outline(amplitude: 0, strokeWidth: 4, in: size)
        XCTAssertEqual(ring.length, 2 * .pi * 21.6, accuracy: 1.5)
    }

    /// An arc cut from an outline is as long as it was asked to be, and may run on past the end.
    func testAnOutlineCanBeCutByLength() {
        let outline = ExpressiveOutlineMeasure(
            ExpressiveRoundedPolygon.circle(sides: 10, radius: 20).cubics
        )
        XCTAssertEqual(outline.length, 2 * .pi * 20, accuracy: 0.2)
        let quarter = outline.length / 4
        for start in [0, 7.3, outline.length - 5] {
            let piece = outline.path(from: start, to: start + quarter)
            XCTAssertEqual(chord(of: piece), 20 * 2.0.squareRoot(), accuracy: 0.1, "from \(start)")
        }
        XCTAssertEqual(chord(of: outline.path(from: 3, to: 3 + outline.length)), 0, accuracy: 0.01)
        XCTAssertTrue(outline.path(from: 5, to: 5).isEmpty)
        XCTAssertTrue(ExpressiveOutlineMeasure([]).path(from: 0, to: 5).isEmpty)
    }

    private func chord(of path: Path) -> CGFloat {
        var first: CGPoint?
        var last = CGPoint.zero
        path.forEach { element in
            switch element {
            case .move(let point): first = first ?? point; last = point
            case .curve(let point, _, _): last = point
            default: break
            }
        }
        guard let first else { return 0 }
        return hypot(last.x - first.x, last.y - first.y)
    }

    func testTheRingsTrackIsWholeUntilThereIsProgress() {
        let style = ExpressiveCircularWavyStyle(
            color: .red, trackColor: .blue,
            stroke: StrokeStyle(lineWidth: 4, lineCap: .round),
            trackStroke: StrokeStyle(lineWidth: 4, lineCap: .round),
            gapSize: 4, wavelength: 15, waveSpeed: 15
        )
        let none = style.trackSpan(progress: 0, covered: 140, length: 136)
        XCTAssertEqual(none.start, 0)
        XCTAssertEqual(none.end, 136)
        let half = style.trackSpan(progress: 0.5, covered: 140, length: 136)
        XCTAssertEqual(half.start, 76)
        XCTAssertEqual(half.end, 128)
    }
}

final class ExpressiveCircularProgressTests: XCTestCase {
    /// Three full turns per six-second cycle, plus four quarter-turns of its own: the arc's start
    /// ends the loop exactly one turn further round than the steady rotation alone would take it.
    func testTheArcGainsAFullExtraTurnEachCycle() {
        let cycle = ExpressiveCircularProgressMotion.cycle
        let start = ExpressiveCircularProgressMotion.rotation(at: 0)
        let end = ExpressiveCircularProgressMotion.rotation(at: cycle - 0.0001)
        XCTAssertEqual(start, 0, accuracy: 0.0001)
        XCTAssertEqual(end, 1080 + 360, accuracy: 1)
    }

    /// Within a cycle the arc only ever moves forwards — it lunges and waits, it never backs up.
    /// At the loop's end it wraps to zero, which is the same place: 1440° is four whole turns.
    func testRotationOnlyEverIncreasesWithinACycle() {
        var previous = -1.0
        for step in 0..<600 {
            let value = ExpressiveCircularProgressMotion.rotation(at: Double(step) / 100)
            XCTAssertGreaterThanOrEqual(value, previous)
            previous = value
        }
        XCTAssertEqual(
            ExpressiveCircularProgressMotion.rotation(at: ExpressiveCircularProgressMotion.cycle),
            0,
            accuracy: 0.0001
        )
        XCTAssertEqual((1080 + 360).truncatingRemainder(dividingBy: 360), 0, accuracy: 0.0001)
    }

    /// The quarter-turns land where Material says: 90° by 300ms, and still 90° at 1500ms.
    func testTheFirstQuarterTurnLandsAndThenHolds() {
        XCTAssertEqual(ExpressiveCircularProgressMotion.rotation(at: 0.3) - 0.3 / 6 * 1080, 90, accuracy: 1)
        XCTAssertEqual(ExpressiveCircularProgressMotion.rotation(at: 1.4) - 1.4 / 6 * 1080, 90, accuracy: 1)
    }

    /// The arc grows to 87% of the ring and comes back to 10%, and never leaves that range.
    func testSweepStaysBetweenItsTwoLimits() {
        for step in 0...600 {
            let sweep = ExpressiveCircularProgressMotion.sweep(at: Double(step) / 100)
            XCTAssertGreaterThanOrEqual(sweep, ExpressiveCircularProgressMotion.minimumSweep - 0.0001)
            XCTAssertLessThanOrEqual(sweep, ExpressiveCircularProgressMotion.maximumSweep + 0.0001)
        }
        XCTAssertEqual(
            ExpressiveCircularProgressMotion.sweep(at: 3),
            ExpressiveCircularProgressMotion.maximumSweep,
            accuracy: 0.0001
        )
    }

    /// They turn at an even pace: a sixth of the way after 50ms.
    func testTheQuarterTurnsAreLinear() {
        XCTAssertEqual(ExpressiveCircularProgressMotion.rotation(at: 0.05) - 0.05 / 6 * 1080, 15, accuracy: 0.001)
        XCTAssertEqual(ExpressiveCircularProgressMotion.rotation(at: 1.65) - 1.65 / 6 * 1080, 135, accuracy: 0.001)
    }

    /// The gap opens along with the arc, and once there is no room for a track it folds back on
    /// itself, as Compose's does.
    func testTheTrackBesideAnArc() {
        let ring = ExpressiveArcGeometry(size: CGSize(width: 40, height: 40), thickness: 4, gap: 4)
        let gap = ring.gapDegrees
        XCTAssertEqual(ring.track(from: 270, sweep: 0).start, 270)
        XCTAssertEqual(ring.track(from: 270, sweep: 0).sweep, 360, "a whole ring")
        XCTAssertEqual(ring.track(from: 270, sweep: 10).sweep, 330, accuracy: 0.0001)
        XCTAssertEqual(ring.track(from: 270, sweep: 180).start, 450 + gap, accuracy: 0.0001)
        XCTAssertEqual(ring.track(from: 270, sweep: 180).sweep, 180 - 2 * gap, accuracy: 0.0001)
        XCTAssertLessThan(ring.track(from: 270, sweep: 324).sweep, 0)
    }

    /// A 4pt gap is a wider angle on a small ring than a big one, and it takes another 4 for the
    /// round caps either side of it. Compose measures it along the outside of the ring.
    func testTheGapAngleShrinksAsTheRingGrows() {
        let small = ExpressiveArcGeometry(size: CGSize(width: 40, height: 40), thickness: 4, gap: 4)
        let large = ExpressiveArcGeometry(size: CGSize(width: 80, height: 80), thickness: 4, gap: 4)
        XCTAssertGreaterThan(small.gapDegrees, large.gapDegrees)
        XCTAssertEqual(small.gapDegrees, 8 / (.pi * 40) * 360, accuracy: 0.001)
        let butt = ExpressiveArcGeometry(
            size: CGSize(width: 40, height: 40), thickness: 4, gap: 4, lineCap: .butt
        )
        XCTAssertEqual(butt.gapDegrees, small.gapDegrees / 2, accuracy: 0.001)
        XCTAssertEqual(ExpressiveArcGeometry(size: .zero, thickness: 4, gap: 4).gapDegrees, 0)
    }
}

#if os(macOS)
/// What a window shows at this moment.
@MainActor
func drawing(of window: NSWindow) -> NSBitmapImageRep? {
    guard let view = window.contentView,
          let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
    view.cacheDisplay(in: view.bounds, to: bitmap)
    return bitmap
}

@MainActor
final class ExpressiveProgressDrawingTests: XCTestCase {
    /// The clock of a flat wave stops, and an indicator that moves without one must not stop with it.
    func testAnIndeterminateIndicatorMovesOnWithoutItsWave() throws {
        let indicators = [
            AnyView(ExpressiveLinearWavyProgressIndicator(amplitude: 0)),
            AnyView(ExpressiveLinearWavyProgressIndicator(waveSpeed: 0)),
            AnyView(ExpressiveCircularWavyProgressIndicator(amplitude: 0)),
            AnyView(ExpressiveCircularWavyProgressIndicator(waveSpeed: 0))
        ]
        let windows = indicators.map { offscreenWindow($0, size: CGSize(width: 200, height: 60)) }
        defer { windows.forEach { $0.close() } }
        settle(1.6)
        let before = try windows.map { try XCTUnwrap(drawing(of: $0)?.tiffRepresentation) }
        settle(0.4)
        for (index, window) in windows.enumerated() {
            XCTAssertNotEqual(drawing(of: window)?.tiffRepresentation, before[index], "number \(index) stands still")
        }
    }
}
#endif
