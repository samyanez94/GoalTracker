import Foundation
import SwiftData

extension Goal {
	/// Keep the original sequence intact. SwiftData relationships have no guaranteed order.
	var resolvedProgress: GoalProgress {
		let records = (progressRecords ?? []).filter { $0.historyID == historyID && !$0.isDeleted }
		guard !records.isEmpty else { return progress }
		var seen = Set(records.filter(\.hidesLegacyEvent).map(\.id))
		var events = progress.events.filter { seen.insert($0.id).inserted }
		let legacyCount = events.count
		let additions = records.filter { !$0.hidesLegacyEvent && $0.delta.isFinite }
			.map(\.event)
			.sorted {
				if $0.timestamp == $1.timestamp { return $0.id.uuidString < $1.id.uuidString }
				return $0.timestamp < $1.timestamp
			}
		events.append(contentsOf: additions.filter { seen.insert($0.id).inserted })
		switch progress {
		case .measurable(let value):
			return .measurable(value.resolving(events))
		case .outcome(let value):
			return .outcome(value.resolving(events, legacyCount: legacyCount))
		}
	}
}
