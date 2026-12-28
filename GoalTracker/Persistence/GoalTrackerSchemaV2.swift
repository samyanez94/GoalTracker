import SwiftData

enum GoalTrackerSchemaV2: VersionedSchema {
	static let versionIdentifier = Schema.Version(2, 0, 0)

	static var models: [any PersistentModel.Type] {
		[Goal.self, Tag.self, GoalProgressRecord.self]
	}
}
