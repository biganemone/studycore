import Foundation

/// A course app's progress, kept in one SQLite file (Application Support/progress.db): units
/// read, the cards each unit added and their FSRS state, quiz attempts, and how many cards each
/// deck has shown today.
///
/// A **unit** is the course's own id for a lesson or exercise ("12" in Latin Tutor, "w12" or
/// "nh:4" in Greek Tutor) with its place in the course (`order`), which decides the order new
/// cards come in. A **deck** is a named group of cards ("vocabulary", "grammar"); each app
/// declares its own.
///
/// Schema version 2. A version 1 file (Latin Tutor before StudyCore, keyed by lesson number) is
/// migrated in place the first time it's opened: lesson n becomes unit "n" at order n.
public final class CourseProgress {
    private let db: SQLiteDatabase
    static let schemaVersion = 2

    public static var defaultURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("progress.db")
    }

    public init(url: URL = CourseProgress.defaultURL) throws {
        db = try SQLiteDatabase(url: url, mode: .readWrite)
        try db.executeScript("PRAGMA journal_mode = WAL")
        let version = Int(try db.string("PRAGMA user_version") ?? "0") ?? 0
        guard version < Self.schemaVersion else { return }
        try db.executeScript("BEGIN")
        do {
            try db.executeScript("""
                CREATE TABLE IF NOT EXISTS unit_read (unit TEXT PRIMARY KEY, at INTEGER);
                CREATE TABLE IF NOT EXISTS unit_carded (unit TEXT PRIMARY KEY, at INTEGER);
                CREATE TABLE IF NOT EXISTS course_card (id TEXT PRIMARY KEY, deck TEXT, unit TEXT,
                    unit_order INTEGER, ord INTEGER, state TEXT);
                CREATE INDEX IF NOT EXISTS course_card_order ON course_card(deck, unit_order, ord);
                CREATE TABLE IF NOT EXISTS attempt (id INTEGER PRIMARY KEY, unit TEXT, at INTEGER,
                    correct INTEGER, total INTEGER, wrong TEXT, missed_kinds TEXT);
                CREATE TABLE IF NOT EXISTS day_count (day TEXT, deck TEXT, new INTEGER, reviewed INTEGER,
                    PRIMARY KEY (day, deck));
                """)
            if try hasTable("lesson_read") { try migrateFromLessons() }
            try db.executeScript("PRAGMA user_version = \(Self.schemaVersion); COMMIT")
        } catch {
            try? db.executeScript("ROLLBACK")
            throw error
        }
    }

    private func hasTable(_ name: String) throws -> Bool {
        try db.string("SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?", [name]) != nil
    }

    /// Version 1 (Latin Tutor): integer lessons. day_count is unchanged.
    private func migrateFromLessons() throws {
        try db.executeScript("""
            INSERT OR IGNORE INTO unit_read SELECT CAST(lesson AS TEXT), at FROM lesson_read;
            INSERT OR IGNORE INTO unit_carded SELECT CAST(lesson AS TEXT), at FROM cards_added;
            INSERT OR IGNORE INTO course_card SELECT id, deck, CAST(lesson AS TEXT), lesson, ord, state FROM card;
            INSERT OR IGNORE INTO attempt SELECT id, CAST(lesson AS TEXT), at, correct, total, wrong, missed_kinds
                FROM quiz_attempt;
            DROP TABLE lesson_read; DROP TABLE cards_added; DROP TABLE card; DROP TABLE quiz_attempt;
            """)
    }

    // MARK: Reading

    public func markRead(unit: String) {
        try? db.execute("INSERT OR IGNORE INTO unit_read VALUES (?, ?)", [unit, Self.now()])
    }

    public func readUnits() -> Set<String> {
        var out = Set<String>()
        try? db.query("SELECT unit FROM unit_read") { out.insert($0.string(0) ?? "") }
        return out
    }

    // MARK: Cards

    /// A group of cards: "vocabulary", "grammar". Apps declare theirs as static members.
    public struct Deck: RawRepresentable, Hashable, Identifiable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public init(_ rawValue: String) { self.rawValue = rawValue }
        public var id: String { rawValue }
    }

    public struct Card: Identifiable, Hashable {
        public let id: String
        public let deck: Deck
        public let unit: String
        public let unitOrder: Int
        public let ord: Int
        public var state: CardState?
        public var isNew: Bool { state == nil }

        public init(id: String, deck: Deck, unit: String, unitOrder: Int, ord: Int, state: CardState? = nil) {
            self.id = id; self.deck = deck; self.unit = unit; self.unitOrder = unitOrder; self.ord = ord
            self.state = state
        }
    }

    /// Adds a unit's cards (new, unscheduled); cards it already has are left as they are.
    public func addCards(unit: String, order: Int, _ cards: [(id: String, deck: Deck)]) {
        try? db.executeScript("BEGIN")
        for (i, c) in cards.enumerated() {
            try? db.execute("""
                INSERT OR IGNORE INTO course_card (id, deck, unit, unit_order, ord, state) VALUES (?, ?, ?, ?, ?, NULL)
                """, [c.id, c.deck.rawValue, unit, order, i])
        }
        try? db.execute("INSERT OR IGNORE INTO unit_carded VALUES (?, ?)", [unit, Self.now()])
        try? db.executeScript("COMMIT")
    }

    public func unitsWithCards() -> Set<String> {
        var out = Set<String>()
        try? db.query("SELECT unit FROM unit_carded") { out.insert($0.string(0) ?? "") }
        return out
    }

    /// Cards in course order, optionally one deck's or one unit's.
    public func cards(deck: Deck? = nil, unit: String? = nil) -> [Card] {
        var sql = "SELECT id, deck, unit, unit_order, ord, state FROM course_card WHERE 1"
        var args: [Any?] = []
        if let deck { sql += " AND deck = ?"; args.append(deck.rawValue) }
        if let unit { sql += " AND unit = ?"; args.append(unit) }
        sql += " ORDER BY unit_order, ord"
        var out: [Card] = []
        try? db.query(sql, args) { r in
            out.append(Card(id: r.string(0) ?? "", deck: Deck(r.string(1) ?? ""), unit: r.string(2) ?? "",
                            unitOrder: r.int(3), ord: r.int(4), state: Self.decode(r.string(5))))
        }
        return out
    }

    public func save(_ card: Card) {
        try? db.execute("UPDATE course_card SET state = ? WHERE id = ?", [Self.encode(card.state), card.id])
    }

    // MARK: Today

    public static func dayKey(_ date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public func today(_ deck: Deck, now: Date = Date()) -> DayCount {
        var out = DayCount()
        try? db.query("SELECT new, reviewed FROM day_count WHERE day = ? AND deck = ?",
                      [Self.dayKey(now), deck.rawValue]) { r in
            out = DayCount(new: r.int(0), reviewed: r.int(1))
        }
        return out
    }

    /// Counts one answer toward today's limits.
    public func count(_ deck: Deck, new: Bool, now: Date = Date()) {
        try? db.execute("""
            INSERT INTO day_count (day, deck, new, reviewed) VALUES (?, ?, ?, 1)
            ON CONFLICT(day, deck) DO UPDATE SET new = new + excluded.new, reviewed = reviewed + 1
            """, [Self.dayKey(now), deck.rawValue, new ? 1 : 0])
    }

    /// Days on which any card was studied, newest first (for a streak).
    public func studyDays() -> [String] {
        var out: [String] = []
        try? db.query("SELECT DISTINCT day FROM day_count ORDER BY day DESC") { out.append($0.string(0) ?? "") }
        return out
    }

    // MARK: Quizzes

    public struct Attempt: Identifiable, Hashable {
        public let id: Int
        public let unit: String
        public let date: Date
        public let correct: Int
        public let total: Int
        public let wrong: [String]
        /// The kinds of item missed, with counts ("forms", "sentence", "vocabulary").
        public let missedKinds: [String: Int]
        public var score: Double { total == 0 ? 0 : Double(correct) / Double(total) }
    }

    public func record(unit: String, correct: Int, total: Int, wrong: [String], missedKinds: [String: Int]) {
        try? db.execute("INSERT INTO attempt (unit, at, correct, total, wrong, missed_kinds) VALUES (?, ?, ?, ?, ?, ?)",
                        [unit, Self.now(), correct, total, Self.json(wrong), Self.json(missedKinds)])
    }

    /// Attempts, newest first.
    public func attempts(unit: String? = nil) -> [Attempt] {
        var out: [Attempt] = []
        var sql = "SELECT id, unit, at, correct, total, wrong, missed_kinds FROM attempt"
        var args: [Any?] = []
        if let unit { sql += " WHERE unit = ?"; args.append(unit) }
        try? db.query(sql + " ORDER BY at DESC, id DESC", args) { r in
            out.append(Attempt(id: r.int(0), unit: r.string(1) ?? "", date: Date(timeIntervalSince1970: TimeInterval(r.int(2))),
                               correct: r.int(3), total: r.int(4),
                               wrong: Self.parse(r.string(5)) as? [String] ?? [],
                               missedKinds: Self.parse(r.string(6)) as? [String: Int] ?? [:]))
        }
        return out
    }

    /// Best score per unit.
    public func bestScores() -> [String: Double] {
        var out: [String: Double] = [:]
        try? db.query("SELECT unit, max(CAST(correct AS REAL) / total) FROM attempt WHERE total > 0 GROUP BY unit") { r in
            out[r.string(0) ?? ""] = Double(r.string(1) ?? "0") ?? 0
        }
        return out
    }

    /// Forgets everything.
    public func reset() {
        try? db.executeScript("""
            DELETE FROM unit_read; DELETE FROM unit_carded; DELETE FROM course_card;
            DELETE FROM attempt; DELETE FROM day_count;
            """)
    }

    // MARK: Encoding

    private static func now() -> Int { Int(Date().timeIntervalSince1970) }

    private static func encode(_ state: CardState?) -> String? {
        guard let state, let data = try? JSONEncoder().encode(state) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func decode(_ text: String?) -> CardState? {
        guard let data = text?.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(CardState.self, from: data)
    }

    private static func json(_ value: Any) -> String? {
        (try? JSONSerialization.data(withJSONObject: value)).flatMap { String(data: $0, encoding: .utf8) }
    }

    private static func parse(_ text: String?) -> Any? {
        text?.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) }
    }
}
