#if DEBUG

import SwiftUI

struct DebugCloudKitSchemaView: View {
	// All windows share one initialization attempt per launch.
	private static let initialization = Task {
		try await DebugCloudKitSchema.initialize()
	}

	@State private var result: String?

	var body: some View {
		VStack {
			Text(verbatim: GoalTrackerModelContainer.cloudKitIdentifier)
				.bold()
			if let result {
				ScrollView {
					Text(verbatim: result)
						.textSelection(.enabled)
				}
			} else {
				ProgressView()
				Text(verbatim: "Initializing the development schema…")
			}
		}
		.padding()
		.task {
			do {
				try await Self.initialization.value
				result = "Development schema initialized. Review the changes in CloudKit Console."
			} catch {
				result = "CloudKit schema initialization failed. Check iCloud sign-in and the development entitlement, then run again.\n\n\(String(reflecting: error))"
			}
		}
	}
}

#endif
