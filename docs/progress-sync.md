# Progress sync in schema V2

V2 keeps the V1 progress value as configuration and historical baseline. Upgrading never copies events. Read `goal.resolvedProgress` for calculations and display. Only the persisted baseline belongs in snapshots and configuration edits.

- Each new change creates a related record. Use the event UUID for identity. Resolve additions in timestamp order, breaking ties by UUID.
- Measurable changes are deltas. Relative adjustments are limited by the displayed value and never compensate for missing records. If the raw total is −2, tapping +1 records +1 and the display stays at zero until the total becomes positive. Complete and reset use the raw total to reach the target or zero. Two independent adjustments both count, including two attempts to set the same numeric target.
- For binary goals the latest V2 action in the period determines completion. A single reset clears duplicate completions.
- Deleting a V2 event deletes its record. Deleting a V1 event removes it directly from the embedded array. Concurrent edits to that array can overwrite each other. A batch is rejected if the remaining V1 history or the combined history would be invalid.
- Changing tracking type starts a new history. Late records from the old history are ignored.
- Goal deletion cascades to linked records. A detached record cannot recreate a goal. Avoid purging detached records during sync because relationships may arrive later.

Older clients see only the V1 field. They cannot see V2 additions. Avoid editing the same goal across app versions, especially changing tracking type. Simultaneous edits to configuration still share a single value.

## Initialize the development CloudKit schema

1. Select **GoalTracker CloudKit Schema** in Xcode. Use a development-signed Debug build on an iCloud-signed-in device with the Development CloudKit entitlement.
2. Run the scheme once. Its `-goaltracker.initializeCloudKitSchema` argument opens a status screen. The tool uses a temporary SQLite store and the same SwiftData schema as Moku. It writes representative records to the development environment and removes them through Apple's initialization API. It does not open the app's regular store or deploy to production.
3. After success, switch back to **GoalTracker**. In [CloudKit Console](https://icloud.developer.apple.com/), open CloudKit Database, select `iCloud.com.samuel.Moku` and Development, then review **Deploy Schema Changes**. Check `CD_details`, `CD_targetDate` and `CD_historyID` on `CD_Goal`, plus `CD_historyID` and `CD_goal` on `CD_GoalProgressRecord`.
4. If initialization fails, check sign-in, signing and the error on screen. Stop and run the utility again after correcting the problem. Review all changes before promoting the schema separately.

## Before release

Use a test iCloud account and two physical devices. Check the same goal IDs and event IDs after both devices finish syncing and after relaunch.

1. Install the prior build, create recurring and one-time goals with tags, reminders and history, then upgrade both devices. Check totals, history, streaks and reminders. Reinstall on one device and confirm the same results after sync.
2. Start with 3 of 12. Take both devices offline and add one on each. Reconnect in both orders in separate runs. Expect 5 with both distinct additions exactly once.
3. Complete the same daily goal offline on both devices. Sync and reset once. Verify pending status on both.
4. Delete one old and one new event while adding another on the other device. Verify only the intended entries disappear.
5. Repeat with a tracking type change and with goal deletion during an offline addition. Verify no old history appears in the new type and no goal returns.
6. Verify the additive record type, fields and relationships in the development CloudKit schema. Deploy the schema changes to production before distributing the build via TestFlight. Verify an upgrade with a test account before App Store rollout.
