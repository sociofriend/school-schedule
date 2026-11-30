import Foundation

/// iOS ships no Armenian UI, so the app pins dates and pickers to `hy_AM` itself rather than following the device region.
extension Locale {
    static let armenian = Locale(identifier: "hy_AM")
}

extension Date {
    /// Always zero-padded 24-hour "09:05", the one time format used app-wide (same as `PeriodRange.format`).
    func armenianTime(calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: self)
        return PeriodRange.format((c.hour ?? 0) * 60 + (c.minute ?? 0))
    }
    /// "երկուշաբթի, 16 նոյեմբերի"
    var armenianLongDay: String { formatted(.dateTime.weekday(.wide).day().month(.wide).locale(.armenian)) }
    /// "երկ, 16 նոյ"
    var armenianShortDay: String { formatted(.dateTime.weekday().day().month().locale(.armenian)) }
    /// "այսօր (երկ, 16 նոյ)", "վաղը (…)", "երեկ (…)", otherwise the short day, counted from `reference`.
    func armenianRelativeDay(from reference: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: reference), to: calendar.startOfDay(for: self)).day
        let word: String? = switch days ?? .min {
        case 0: "այսօր"
        case 1: "վաղը"
        case -1: "երեկ"
        default: nil
        }
        return word.map { "\($0) (\(armenianShortDay))" } ?? armenianShortDay
    }
}
