import Foundation
import ShelfLifeCore
import UserNotifications

enum ReminderScheduler {
    static let hourKey = "reminderHour"
    static let defaultHour = 9

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// 在主线程回传用户是否关闭了通知。
    static func checkDenied(_ completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let isDenied = settings.authorizationStatus == .denied
            DispatchQueue.main.async { completion(isDenied) }
        }
    }

    /// 按当前清单重建全部提醒。
    static func reschedule(items: [FoodItem], hour: Int) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        let today = CalendarDay.today
        let isPastHour = Calendar.current.component(.hour, from: Date()) >= hour
        let plan = ReminderPlan.make(
            items: items.map { (name: $0.displayName, expiry: $0.expiry) },
            from: isPastHour ? today.adding(days: 1) : today
        )
        for reminder in plan {
            let content = UNMutableNotificationContent()
            content.title = "食品保质期提醒"
            content.body = reminder.body
            content.sound = .default
            var time = DateComponents()
            time.calendar = Calendar(identifier: .gregorian)
            time.year = reminder.day.year
            time.month = reminder.day.month
            time.day = reminder.day.day
            time.hour = hour
            let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: false)
            center.add(UNNotificationRequest(
                identifier: "expiry-\(reminder.day.key)", content: content, trigger: trigger
            ))
        }
    }
}
