import Foundation
import UserNotifications
import PitchRules

/// A "can pitch again" notification for the morning a player's rest ends.
struct RestReminder: Hashable {
    let playerID: UUID
    let name: String
    let day: DayStamp
    /// Max pitches that day, if a limit applies.
    let maxPitches: Int?
    let guidelines: String

    var title: String { "\(name) can pitch again today" }

    var body: String {
        guard let maxPitches else { return "Rest is over." }
        return "Up to \(maxPitches) pitches, within \(guidelines) guidelines. Log every outing to keep this accurate."
    }
}

enum ReminderSettings {
    static let restKey = "remindRestEnds"
    static let dailyKey = "remindDailyLog"
    static let dailyMinutesKey = "remindDailyLogMinutes"
    /// 7:00 PM
    static let defaultDailyMinutes = 19 * 60
    /// Rest reminders arrive at 8:00 AM.
    static let restHour = 8
}

enum Reminders {
    /// One reminder per player who is resting today, for the day they can pitch again.
    static func restReminders(players: [Player], customSets: [CustomRuleSet], today: DayStamp) -> [RestReminder] {
        players.compactMap { player in
            let status = PlayerStatus(player: player, customSets: customSets, today: today)
            guard case .rest(let until, _) = status.evaluation.status else { return nil }
            // Only what's logged so far: nothing after today is known yet.
            let later = PitchingEngine.evaluate(outings: player.records.filter { $0.day <= today }, today: until,
                                                ruleSet: status.ruleSet,
                                                ageGroup: player.ageGroup(in: status.ruleSet, on: until))
            var maxPitches: Int?
            if case .ready(let max, _, _) = later.status { maxPitches = max }
            return RestReminder(playerID: player.id, name: player.firstName, day: until,
                                maxPitches: maxPitches, guidelines: StatusText.guidelinesName(status.ruleSet))
        }
        .sorted { ($0.day, $0.name) < ($1.day, $1.name) }
    }
}

/// Local notifications only. Everything this app schedules is removed and re-added on each sync,
/// so edits and deletions never leave a stale reminder behind.
@MainActor
enum NotificationScheduler {
    static let restPrefix = "rest-"
    static let dailyID = "daily-log"

    private static var center: UNUserNotificationCenter { .current() }

    static func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func isDenied() async -> Bool {
        await center.notificationSettings().authorizationStatus == .denied
    }

    static func sync(rest: [RestReminder], restEnabled: Bool, dailyMinutes: Int?) async {
        let ours = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(restPrefix) || $0 == dailyID }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        if restEnabled {
            for reminder in rest {
                let content = UNMutableNotificationContent()
                content.title = reminder.title
                content.body = reminder.body
                content.sound = .default
                let when = DateComponents(year: reminder.day.year, month: reminder.day.month, day: reminder.day.day,
                                          hour: ReminderSettings.restHour)
                let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: restPrefix + reminder.playerID.uuidString,
                                                            content: content, trigger: trigger))
            }
        }

        if let dailyMinutes {
            let content = UNMutableNotificationContent()
            content.title = "Pitch today?"
            content.body = "Log it in seconds so the pitch count stays complete."
            content.sound = .default
            let when = DateComponents(hour: dailyMinutes / 60, minute: dailyMinutes % 60)
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: dailyID, content: content, trigger: trigger))
        }
    }
}
