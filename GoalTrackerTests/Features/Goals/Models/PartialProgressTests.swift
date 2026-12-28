import Foundation
import Testing

@testable import GoalTracker

@MainActor
struct PartialProgressTests {
	private let now = ModelTestSupport.date(year: 2026, month: 12, day: 14, hour: 12)
	private let calendar = ModelTestSupport.calendar

	@Test(arguments: [false, true])
	func incrementPreservesStepWhileCreditIsMissing(recurring: Bool) {
		let goal = makeGoal(recurring: recurring, deltas: [-2])
		#expect(goal.currentProgressValue(at: now, calendar: calendar) == 0)
		#expect(goal.incrementProgress(timestamp: now, calendar: calendar))
		#expect(goal.resolvedProgress.events.last?.delta == 1)

		goal.addRecord(GoalProgressEvent(delta: 5, timestamp: now.addingTimeInterval(-120)))
		#expect(goal.currentProgressValue(at: now, calendar: calendar) == 4)
	}

	@Test(arguments: [false, true])
	func decrementPreservesStepWhileDebitIsMissing(recurring: Bool) {
		let goal = makeGoal(recurring: recurring, deltas: [8, 4])
		#expect(goal.currentProgressValue(at: now, calendar: calendar) == 10)
		#expect(goal.decrementProgress(timestamp: now, calendar: calendar))
		#expect(goal.resolvedProgress.events.last?.delta == -1)

		goal.addRecord(GoalProgressEvent(delta: -3, timestamp: now.addingTimeInterval(-90)))
		#expect(goal.currentProgressValue(at: now, calendar: calendar) == 8)
	}

	@Test(arguments: [false, true])
	func customAdjustmentsPreserveSignedAmountsOutsideBounds(recurring: Bool) {
		let goal = makeGoal(recurring: recurring, deltas: [-2])
		#expect(goal.updateProgress(by: 2.5, timestamp: now, calendar: calendar))
		#expect(goal.resolvedProgress.events.last?.delta == 2.5)

		let overTarget = makeGoal(recurring: recurring, deltas: [8, 4])
		#expect(overTarget.updateProgress(by: -2.5, timestamp: now, calendar: calendar))
		#expect(overTarget.resolvedProgress.events.last?.delta == -2.5)
	}

	@Test(arguments: [false, true])
	func blockedAdjustmentsLeavePartialHistoryUntouched(recurring: Bool) {
		let goal = makeGoal(recurring: recurring, deltas: [-2])
		#expect(!goal.decrementProgress(timestamp: now, calendar: calendar))
		#expect(!goal.updateProgress(by: 0, timestamp: now, calendar: calendar))
		let overTarget = makeGoal(recurring: recurring, deltas: [8, 4])
		#expect(!overTarget.incrementProgress(timestamp: now, calendar: calendar))
	}

	@Test(arguments: [false, true])
	func completeAndResetStillReachAbsoluteValues(recurring: Bool) {
		let goal = makeGoal(recurring: recurring, deltas: [-2])
		#expect(goal.complete(timestamp: now, calendar: calendar))
		#expect(goal.currentProgressValue(at: now, calendar: calendar) == 10)

		let overTarget = makeGoal(recurring: recurring, deltas: [8, 4])
		#expect(overTarget.toggleCompletion(timestamp: now, calendar: calendar))
		#expect(overTarget.resolvedProgress.events.last?.delta == -12)
	}

	private func makeGoal(recurring: Bool, deltas: [Double]) -> Goal {
		let goal = Goal(
			name: "Read",
			progress: .measurable(currentValue: 0, targetValue: 10),
			recurrence: recurring ? GoalRecurrence(cadence: .daily) : nil
		)
		if recurring {
			goal.addRecord(GoalProgressEvent(delta: 6, timestamp: now.addingTimeInterval(-86_400)))
		}
		for (index, delta) in deltas.enumerated() {
			goal.addRecord(GoalProgressEvent(delta: delta, timestamp: now.addingTimeInterval(Double(index) * 60 - 100)))
		}
		return goal
	}
}
