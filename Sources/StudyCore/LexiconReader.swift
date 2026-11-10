import Foundation

/// Reads a lexicon.db as both apps' pipelines write it:
/// `entry` (raw-DEFLATE HTML), `shortdef`, and `resolve` (lemma → entries, precomputed so a tap
/// is a couple of indexed queries), plus, where present, `form` (word form → its possible lemmas).
/// Dictionary ids are plain strings ("lsj", "ls", "dooge" …); each app maps them to its own type.
public final class LexiconReader {
    private let db: SQLiteDatabase
    private let hasForms: Bool
    private let hasQuantity: Bool

    public struct Entry: Identifiable, Hashable {
        public let id: Int
        public let dictionary: String
        public let headword: String
        public let html: String
        /// How the lemma was matched: "exact", "alias", "form", "accentless", "within" …
        public let match: String
        public let partOfSpeech: String?
    }

    public struct ShortDefinition: Hashable {
        public let text: String
        public let partOfSpeech: String?
    }

    public struct Resolution {
        /// In resolve order (the pipeline's display order), grouped by nothing.
        public var entries: [Entry] = []
        public var shortDefinitions: [ShortDefinition] = []
    }

    /// A reading of a word form: its lemma and Morpheus-style features ("fem gen sg").
    public struct FormReading: Hashable {
        public let lemmaKey: String
        public let lemma: String
        public let partOfSpeech: String?
        public let features: String?
        /// The reading's spelling with its long vowels ("agricolā" for the ablative), where the file has it.
        public let quantity: String?
    }

    public init(url: URL) throws {
        db = try SQLiteDatabase(url: url)
        hasForms = (try? db.string("SELECT name FROM sqlite_master WHERE type='table' AND name='form'")) != nil
        var columns: Set<String> = []
        if hasForms { try? db.query("PRAGMA table_info(form)") { r in if let n = r.string(1) { columns.insert(n) } } }
        hasQuantity = columns.contains("quantity")
    }

    /// Entries and short definitions for a lemma key, in the pipeline's order.
    public func resolve(lemmaKey: String) -> Resolution {
        var result = Resolution()
        var targets: [(dict: String, target: Int, how: String)] = []
        try? db.query("SELECT dict, target, how FROM resolve WHERE lemma_key = ? ORDER BY rowid", [lemmaKey]) { r in
            targets.append((r.string(0) ?? "", r.int(1), r.string(2) ?? ""))
        }
        for t in targets {
            if t.dict == "short" {
                try? db.query("SELECT def, pos FROM shortdef WHERE rowid = ?", [t.target]) { r in
                    if let def = r.string(0) { result.shortDefinitions.append(ShortDefinition(text: def, partOfSpeech: r.string(1))) }
                }
            } else {
                try? db.query("SELECT id, headword, html, pos FROM entry WHERE id = ?", [t.target]) { r in
                    result.entries.append(Entry(id: r.int(0), dictionary: t.dict, headword: r.string(1) ?? "",
                                                html: Self.inflate(r.data(2)) ?? "", match: t.how,
                                                partOfSpeech: r.string(3)))
                }
            }
        }
        return result
    }

    /// The possible lemmas of a word form (its lookup key), best first. Empty if the file has no `form` table.
    public func readings(formKey: String) -> [FormReading] {
        guard hasForms else { return [] }
        var out: [FormReading] = []
        let sql = "SELECT lemma_key, lemma, pos, features\(hasQuantity ? ", quantity" : "") FROM form WHERE key = ? ORDER BY rank"
        try? db.query(sql, [formKey]) { r in
            out.append(FormReading(lemmaKey: r.string(0) ?? "", lemma: r.string(1) ?? "", partOfSpeech: r.string(2),
                                   features: r.string(3), quantity: hasQuantity ? r.string(4) : nil))
        }
        return out
    }

    /// A value from the `meta` table (e.g. "build"), if the file has one.
    public func meta(_ key: String) -> String? {
        try? db.string("SELECT value FROM meta WHERE key = ?", [key])
    }

    /// Entries are stored as raw DEFLATE, which is what Apple calls `.zlib`.
    public static func inflate(_ data: Data?) -> String? {
        guard let data, let out = try? (data as NSData).decompressed(using: .zlib) else { return nil }
        return String(data: out as Data, encoding: .utf8)
    }
}
