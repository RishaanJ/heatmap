import Foundation
import SQLite3

private let QH_SQLITE_TRANSIENT = unsafeBitCast(OpaquePointer(bitPattern: -1), to: sqlite3_destructor_type.self)

// Extension on DatabaseManager that provides all aggregation queries.
extension DatabaseManager {

    // MARK: – Heatmap grid (last N days)

    func dayStats(forLastDays days: Int) -> [DayStats] {
        let cutoff = Date().addingTimeInterval(-Double(days) * 86400)
        let sql = """
            SELECT date(timestamp,'unixepoch','localtime') AS day,
                   SUM(CASE WHEN is_active=1 THEN 30 ELSE 0 END) AS secs
            FROM activity_records
            WHERE timestamp >= ?
            GROUP BY day ORDER BY day;
        """
        return queryDayStats(sql: sql, cutoff: cutoff)
    }

    private func queryDayStats(sql: String, cutoff: Date) -> [DayStats] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_double(stmt, 1, cutoff.timeIntervalSince1970)

        let fmt = localDateFormatter()
        var results: [DayStats] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let cStr = sqlite3_column_text(stmt, 0) else { continue }
            let dayStr = String(cString: cStr)
            let secs = Int(sqlite3_column_int(stmt, 1))
            if let date = fmt.date(from: dayStr) {
                results.append(DayStats(date: date, activeMinutes: secs / 60))
            }
        }
        return results
    }

    // MARK: – Hourly breakdown (for one calendar week, binned by hour)

    func hourlyStats(weekContaining date: Date) -> [(hour: Int, minutes: Int)] {
        let cal = Calendar.current
        let weekStart = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date))!
        let weekEnd = cal.date(byAdding: .weekOfYear, value: 1, to: weekStart)!

        let sql = """
            SELECT CAST(strftime('%H', timestamp,'unixepoch','localtime') AS INTEGER) AS hr,
                   SUM(CASE WHEN is_active=1 THEN 30 ELSE 0 END) AS secs
            FROM activity_records
            WHERE timestamp >= ? AND timestamp < ?
            GROUP BY hr ORDER BY hr;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_double(stmt, 1, weekStart.timeIntervalSince1970)
        sqlite3_bind_double(stmt, 2, weekEnd.timeIntervalSince1970)

        var map: [Int: Int] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW {
            let hr = Int(sqlite3_column_int(stmt, 0))
            let secs = Int(sqlite3_column_int(stmt, 1))
            map[hr] = secs / 60
        }
        return (9...21).map { hr in (hour: hr, minutes: map[hr] ?? 0) }
    }

    // MARK: – Top apps

    func topApps(from startDate: Date, to endDate: Date) -> [AppUsage] {
        let sql = """
            SELECT bundle_id, app_name, app_category,
                   SUM(CASE WHEN is_active=1 THEN 30 ELSE 0 END) AS secs
            FROM activity_records
            WHERE timestamp >= ? AND timestamp < ?
            GROUP BY bundle_id
            ORDER BY secs DESC LIMIT 20;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_double(stmt, 1, startDate.timeIntervalSince1970)
        sqlite3_bind_double(stmt, 2, endDate.timeIntervalSince1970)

        var results: [AppUsage] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let bid = String(cString: sqlite3_column_text(stmt, 0))
            let name = String(cString: sqlite3_column_text(stmt, 1))
            let cat = String(cString: sqlite3_column_text(stmt, 2))
            let mins = Int(sqlite3_column_int(stmt, 3)) / 60
            guard mins > 0 else { continue }
            results.append(AppUsage(bundleID: bid, appName: name, activeMinutes: mins, category: cat))
        }
        return results
    }

    // MARK: – All tracked apps (for category management)

    func allTrackedApps() -> [(bundleID: String, appName: String)] {
        let sql = """
            SELECT bundle_id, app_name
            FROM activity_records
            GROUP BY bundle_id
            ORDER BY app_name ASC;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        var results: [(String, String)] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let bid  = String(cString: sqlite3_column_text(stmt, 0))
            let name = String(cString: sqlite3_column_text(stmt, 1))
            results.append((bid, name))
        }
        return results
    }

    // MARK: – Stats aggregates

    func totalActiveMinutes(from startDate: Date, to endDate: Date) -> Int {
        let sql = """
            SELECT SUM(CASE WHEN is_active=1 THEN 30 ELSE 0 END)
            FROM activity_records WHERE timestamp >= ? AND timestamp < ?;
        """
        return singleInt(sql: sql, p1: startDate.timeIntervalSince1970, p2: endDate.timeIntervalSince1970) / 60
    }

    func mostProductiveHour(on date: Date) -> Int? {
        let (s, e) = dayBounds(date)
        let sql = """
            SELECT CAST(strftime('%H', timestamp,'unixepoch','localtime') AS INTEGER) AS hr,
                   SUM(CASE WHEN is_active=1 THEN 1 ELSE 0 END) AS cnt
            FROM activity_records WHERE timestamp >= ? AND timestamp < ?
            GROUP BY hr ORDER BY cnt DESC LIMIT 1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_double(stmt, 1, s)
        sqlite3_bind_double(stmt, 2, e)
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        let hr = Int(sqlite3_column_int(stmt, 0))
        let cnt = Int(sqlite3_column_int(stmt, 1))
        return cnt > 0 ? hr : nil
    }

    func currentStreak() -> Int {
        let sql = """
            SELECT date(timestamp,'unixepoch','localtime') AS day,
                   SUM(CASE WHEN is_active=1 THEN 30 ELSE 0 END) AS secs
            FROM activity_records GROUP BY day ORDER BY day DESC;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return 0 }
        defer { sqlite3_finalize(stmt) }

        let fmt = localDateFormatter()
        var dayMap: [String: Int] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let cStr = sqlite3_column_text(stmt, 0) else { continue }
            dayMap[String(cString: cStr)] = Int(sqlite3_column_int(stmt, 1))
        }

        let cal = Calendar.current
        var check = cal.startOfDay(for: Date())
        var streak = 0
        while true {
            let key = fmt.string(from: check)
            if (dayMap[key] ?? 0) >= 3600 {
                streak += 1
                check = cal.date(byAdding: .day, value: -1, to: check)!
            } else {
                break
            }
        }
        return streak
    }

    func trackedDaysCount() -> Int {
        let sql = """
            SELECT COUNT(DISTINCT date(timestamp,'unixepoch','localtime'))
            FROM activity_records WHERE is_active=1;
        """
        return singleInt(sql: sql, p1: nil, p2: nil)
    }

    func averageDailyActiveMinutes() -> Int {
        let sql = """
            SELECT AVG(secs) FROM (
                SELECT SUM(CASE WHEN is_active=1 THEN 30 ELSE 0 END) AS secs
                FROM activity_records
                GROUP BY date(timestamp,'unixepoch','localtime')
                HAVING secs > 0
            );
        """
        return singleInt(sql: sql, p1: nil, p2: nil) / 60
    }

    func bestDayThisWeek() -> (date: Date, minutes: Int)? {
        let cal = Calendar.current
        let weekStart = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date()))!
        let sql = """
            SELECT date(timestamp,'unixepoch','localtime') AS day,
                   SUM(CASE WHEN is_active=1 THEN 30 ELSE 0 END) AS secs
            FROM activity_records WHERE timestamp >= ?
            GROUP BY day ORDER BY secs DESC LIMIT 1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_double(stmt, 1, weekStart.timeIntervalSince1970)
        guard sqlite3_step(stmt) == SQLITE_ROW,
              let cStr = sqlite3_column_text(stmt, 0) else { return nil }
        let secs = Int(sqlite3_column_int(stmt, 1))
        let date = localDateFormatter().date(from: String(cString: cStr))
        return date.map { ($0, secs / 60) }
    }

    // MARK: – Helpers

    private func singleInt(sql: String, p1: Double?, p2: Double?) -> Int {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return 0 }
        defer { sqlite3_finalize(stmt) }
        if let v = p1 { sqlite3_bind_double(stmt, 1, v) }
        if let v = p2 { sqlite3_bind_double(stmt, 2, v) }
        return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int(stmt, 0)) : 0
    }

    private func dayBounds(_ date: Date) -> (Double, Double) {
        let cal = Calendar.current
        let start = cal.startOfDay(for: date)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        return (start.timeIntervalSince1970, end.timeIntervalSince1970)
    }

    private func localDateFormatter() -> DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f
    }
}
