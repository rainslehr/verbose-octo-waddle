import CloudKit
import Foundation

/// Saves and loads the family's timer in iCloud.
///
/// Each family has one record in the app's public iCloud database, named "family-<CODE>".
/// A second, small record named "viewer-<WATCH-ONLY CODE>" points kids' devices to it.
/// Only people who have the app and know a code can find them. Nothing is sent
/// anywhere except Apple's iCloud.
enum FamilySync {
    static let recordType = "FamilyTimer"
    static let viewerRecordType = "FamilyViewer"

    static var database: CKDatabase { CKContainer.default().publicCloudDatabase }

    static func recordID(for code: String) -> CKRecord.ID {
        CKRecord.ID(recordName: "family-\(code)")
    }

    /// Overwrites the family's timer with this one.
    static func save(_ timer: TimerState, code: String, viewerCode: String, message: String) async throws {
        let record = CKRecord(recordType: recordType, recordID: recordID(for: code))
        record["familyCode"] = code as NSString
        record["viewerCode"] = viewerCode as NSString
        record["timerID"] = timer.id as NSString
        record["label"] = timer.label as NSString
        record["duration"] = NSNumber(value: timer.duration)
        record["endDate"] = timer.endDate as NSDate?
        record["pausedRemaining"] = timer.pausedRemaining.map { NSNumber(value: $0) }
        record["startedBy"] = timer.startedBy as NSString
        record["changedAt"] = timer.changedAt as NSDate
        record["message"] = message as NSString

        let result = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
        if case .failure(let error) = result.saveResults[record.recordID] {
            throw error
        }
    }

    /// The family's current timer and watch-only code, or nil if there is no family with this code.
    static func fetch(code: String) async throws -> (timer: TimerState, viewerCode: String)? {
        do {
            let record = try await database.record(for: recordID(for: code))
            return (timer(from: record), record["viewerCode"] as? String ?? "")
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    /// Creates the record that lets a watch-only code find the family.
    static func saveViewer(viewerCode: String, familyCode: String) async throws {
        let record = CKRecord(recordType: viewerRecordType,
                              recordID: CKRecord.ID(recordName: "viewer-\(viewerCode)"))
        record["familyCode"] = familyCode as NSString
        let result = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
        if case .failure(let error) = result.saveResults[record.recordID] {
            throw error
        }
    }

    /// The family code a watch-only code belongs to, or nil if there isn't one.
    static func familyCode(forViewerCode viewerCode: String) async throws -> String? {
        do {
            let record = try await database.record(for: CKRecord.ID(recordName: "viewer-\(viewerCode)"))
            return record["familyCode"] as? String
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    /// Asks iCloud to notify this device whenever the family's timer changes.
    /// The alert text comes from the record's "message" field, e.g. "Mom started Bath time · 10 min".
    static func subscribe(code: String) async throws {
        let subscription = CKQuerySubscription(
            recordType: recordType,
            predicate: NSPredicate(format: "familyCode == %@", code),
            subscriptionID: "family-\(code)",
            options: [.firesOnRecordCreation, .firesOnRecordUpdate]
        )
        let info = CKSubscription.NotificationInfo()
        info.alertLocalizationKey = "TIMER_UPDATE"   // defined in Localizable.strings as "%@"
        info.alertLocalizationArgs = ["message"]
        info.soundName = "default"
        info.shouldSendContentAvailable = true      // also wake the app so it can set the "time's up" alert
        subscription.notificationInfo = info

        let result = try await database.modifySubscriptions(saving: [subscription], deleting: [])
        if case .failure(let error) = result.saveResults[subscription.subscriptionID] {
            throw error
        }
    }

    static func unsubscribe(code: String) async {
        _ = try? await database.modifySubscriptions(saving: [], deleting: ["family-\(code)"])
    }

    private static func timer(from record: CKRecord) -> TimerState {
        TimerState(
            id: record["timerID"] as? String ?? "",
            label: record["label"] as? String ?? "Timer",
            duration: record["duration"] as? Double ?? 600,
            endDate: record["endDate"] as? Date,
            pausedRemaining: record["pausedRemaining"] as? Double,
            startedBy: record["startedBy"] as? String ?? "",
            changedAt: record["changedAt"] as? Date ?? .distantPast
        )
    }
}
