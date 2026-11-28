import Foundation

enum TestClock {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2024-01-10 12:00:00 UTC
    static let noon = Date(timeIntervalSince1970: 1_704_888_000)

    static func day(_ offset: Int, hour: Int = 12, minute: Int = 0) -> Date {
        let start = calendar.startOfDay(for: noon)
        let day = calendar.date(byAdding: .day, value: offset, to: start)!
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
    }

    static func startOfDay(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: noon))!
    }
}
