//
//  TagV1.swift
//  GoalTracker
//
//  Created by Samuel Yanez on 5/19/26.
//

import Foundation
import SwiftData

// MARK: - GoalTrackerSchemaV1.Tag

extension GoalTrackerSchemaV1 {
	/// A reusable label that can be associated with one or more goals.
	@Model
	final class Tag {
		/// A stable app-level identifier for lookups.
		var id: UUID = UUID()
		/// The display name shown to users.
		var name: String = ""
		/// The normalized name used for duplicate detection and lookup.
		var normalizedName: String = ""
		/// The date the tag was created.
		var createdAt: Date = Date()
		/// Goals currently associated with this tag.
		@Relationship(deleteRule: .nullify, inverse: \Goal.tags) var goals: [Goal]? = []

		init(
			id: UUID = UUID(),
			name: String,
			normalizedName: String? = nil,
			createdAt: Date = Date(),
		) {
			self.id = id
			self.name = name
			self.normalizedName = normalizedName ?? name.lowercased()
			self.createdAt = createdAt
		}
	}
}
