import Foundation
import SQLite3

// SQLITE_TRANSIENT tells SQLite to copy the string before the call returns
private let SQLITE_TRANSIENT = unsafeBitCast(OpaquePointer(bitPattern: -1), to: sqlite3_destructor_type.self)

actor DatabaseManager {
    static let shared = DatabaseManager()

    var db: OpaquePointer?

    private init() {
        openDatabase()
        runMigrations()
    }

    private func openDatabase() {
        let url = Self.databaseURL()
        guard sqlite3_open(url.path, &db) == SQLITE_OK else { return }
        sqlite3_exec(db, "PRAGMA journal_mode=WAL;", nil, nil, nil)
        sqlite3_exec(db, "PRAGMA synchronous=NORMAL;", nil, nil, nil)
        sqlite3_exec(db, "PRAGMA foreign_keys=ON;", nil, nil, nil)
    }

    private func runMigrations() {
        sqlite3_exec(db, """
            CREATE TABLE IF NOT EXISTS activity_records (
                id          INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp   REAL    NOT NULL,
                app_name    TEXT    NOT NULL,
                bundle_id   TEXT    NOT NULL,
                is_active   INTEGER NOT NULL DEFAULT 1,
                app_category TEXT   NOT NULL DEFAULT 'other'
            );
            CREATE INDEX IF NOT EXISTS idx_ts ON activity_records(timestamp);
            CREATE INDEX IF NOT EXISTS idx_bid ON activity_records(bundle_id);
        """, nil, nil, nil)
    }

    static func databaseURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Heatmap", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("activity.db")
    }

    // MARK: – Data management

    func deleteAllData() {
        sqlite3_exec(db, "DELETE FROM activity_records;", nil, nil, nil)
        sqlite3_exec(db, "VACUUM;", nil, nil, nil)
    }

    func exportCSV() -> String {
        let sql = "SELECT timestamp, app_name, bundle_id, is_active, app_category FROM activity_records ORDER BY timestamp ASC;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return "" }
        defer { sqlite3_finalize(stmt) }

        var lines = ["timestamp,app_name,bundle_id,is_active,app_category"]
        let fmt = ISO8601DateFormatter()
        while sqlite3_step(stmt) == SQLITE_ROW {
            let ts  = sqlite3_column_double(stmt, 0)
            let app = String(cString: sqlite3_column_text(stmt, 1))
            let bid = String(cString: sqlite3_column_text(stmt, 2))
            let act = sqlite3_column_int(stmt, 3)
            let cat = String(cString: sqlite3_column_text(stmt, 4))
            let date = fmt.string(from: Date(timeIntervalSince1970: ts))
            lines.append("\(date),\(csvEscape(app)),\(csvEscape(bid)),\(act),\(csvEscape(cat))")
        }
        return lines.joined(separator: "\n")
    }

    private func csvEscape(_ s: String) -> String {
        guard s.contains(",") || s.contains("\"") || s.contains("\n") else { return s }
        return "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\""
    }

    // MARK: – Write

    func insert(_ record: ActivityRecord) {
        let sql = """
            INSERT INTO activity_records (timestamp, app_name, bundle_id, is_active, app_category)
            VALUES (?, ?, ?, ?, ?);
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_double(stmt, 1, record.timestamp.timeIntervalSince1970)
        sqlite3_bind_text(stmt, 2, record.appName, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 3, record.bundleID, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int(stmt, 4, record.isActive ? 1 : 0)
        sqlite3_bind_text(stmt, 5, record.appCategory, -1, SQLITE_TRANSIENT)
        sqlite3_step(stmt)
    }
}
