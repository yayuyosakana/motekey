import Foundation
import MoteKeyShared

/// 登録された記念日・誕生日のうち、今日の前後7日に入るものだけを「誕生日まであと3日」の形の文にする。
/// 日付の計算を AI に任せず、近くない日付は AI に送らない。
enum NearbyAnniversaries {
    static let windowDays = 7

    static func notes(
        for relation: RelationProfile,
        today: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> [String] {
        var notes: [String] = []

        if let month = relation.birthdayMonth, let day = relation.birthdayDay,
           let birthday = nearestOccurrence(month: month, day: day, today: today, calendar: calendar) {
            notes.append(phrase("誕生日", daysUntil: birthday.daysUntil))
        }

        if let start = relation.datingStartDate,
           let anniversary = nearestAnniversary(of: start, today: today, calendar: calendar),
           anniversary.years >= 1 {
            notes.append(phrase("付き合って\(anniversary.years)年の記念日", daysUntil: anniversary.daysUntil))
        }

        if let marriage = relation.marriageDate,
           let anniversary = nearestAnniversary(of: marriage, today: today, calendar: calendar) {
            if anniversary.years >= 1 {
                notes.append(phrase("入籍して\(anniversary.years)年の記念日", daysUntil: anniversary.daysUntil))
            } else if anniversary.years == 0, anniversary.daysUntil > 0 {
                // 婚約中に登録した、これから来る入籍日
                notes.append(phrase("入籍日", daysUntil: anniversary.daysUntil))
            }
        }

        return notes
    }

    private static func phrase(_ name: String, daysUntil: Int) -> String {
        switch daysUntil {
        case 0: return "今日が\(name)"
        case 1...: return "\(name)まであと\(daysUntil)日"
        default: return "\(name)は\(-daysUntil)日前"
        }
    }

    private static func nearestAnniversary(
        of date: Date,
        today: Date,
        calendar: Calendar
    ) -> (years: Int, daysUntil: Int)? {
        let origin = calendar.dateComponents([.year, .month, .day], from: date)
        guard let originYear = origin.year, let month = origin.month, let day = origin.day,
              let nearest = nearestOccurrence(month: month, day: day, today: today, calendar: calendar)
        else { return nil }
        return (nearest.year - originYear, nearest.daysUntil)
    }

    /// 年をまたぐ場合（12/30 に見た 1/2 など）も拾うため、前後の年も見る。
    private static func nearestOccurrence(
        month: Int,
        day: Int,
        today: Date,
        calendar: Calendar
    ) -> (year: Int, daysUntil: Int)? {
        let startOfToday = calendar.startOfDay(for: today)
        let thisYear = calendar.component(.year, from: startOfToday)

        for year in (thisYear - 1)...(thisYear + 1) {
            guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
                  let days = calendar.dateComponents([.day], from: startOfToday, to: date).day,
                  abs(days) <= windowDays
            else { continue }
            return (year, days)
        }
        return nil
    }
}
