import Foundation

struct WeeklyMeeting: Identifiable, Codable, Equatable {
    let name: String
    let speaker: String
    let category: String
    let weekday: Int
    let hour: Int
    let minute: Int
    var location = "Imam Ali Center"
    var id: String { "\(weekday)/\(hour):\(minute)/\(name)" }
    var weekdayLabel: String { ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][weekday - 1] }
    var timeLabel: String { String(format: "%d:%02d %@", hour % 12 == 0 ? 12 : hour % 12, minute, hour < 12 ? "AM" : "PM") }

    func nextOccurrence(after date: Date) -> Date {
        let match = DateComponents(hour: hour, minute: minute, second: 0, weekday: weekday)
        return SpringfieldClock.calendar.nextDate(after: date, matching: match, matchingPolicy: .nextTime)!
    }

    static let regular = [
        WeeklyMeeting(name: "Dua Tawassul", speaker: "Brother Jaafar Al-Sadeq", category: "Supplication", weekday: 3, hour: 19, minute: 0),
        WeeklyMeeting(name: "Dua Kumayl", speaker: "Qari Moqset Moqami", category: "Supplication", weekday: 5, hour: 19, minute: 0),
        WeeklyMeeting(name: "Friday Prayer", speaker: "Sheikh Mustafa Akhound", category: "Congregational prayer", weekday: 6, hour: 13, minute: 10),
        WeeklyMeeting(name: "Qur’an Circle", speaker: "Qari Dr. Komail Sheikhzada", category: "Qur’an", weekday: 6, hour: 18, minute: 0)
    ]
}

extension WeeklyMeeting {
    static func upcoming(after date: Date) -> [(meeting: WeeklyMeeting, date: Date)] {
        regular.map { (meeting: $0, date: $0.nextOccurrence(after: date)) }
            .sorted { $0.date < $1.date }
    }
}
