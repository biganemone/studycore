import XCTest
@testable import StudyCore

private func fixture(_ name: String) -> URL {
    Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")!
}

final class LatinTextTests: XCTestCase {
    /// Vectors produced by latin-tutor's pipeline/latin_text.py (Tests/make_fixtures.py).
    func testMatchesPipeline() throws {
        let data = try Data(contentsOf: fixture("latin_text.json"))
        let v = try JSONSerialization.jsonObject(with: data) as! [String: [String: String]]
        for (word, expected) in v["key"]! { XCTAssertEqual(LatinText.key(word), expected, word) }
        for (word, expected) in v["clean"]! { XCTAssertEqual(LatinText.clean(word), expected, word) }
        for (text, expected) in v["answerKey"]! { XCTAssertEqual(LatinText.answerKey(text), expected, text) }
    }

    func testAnswersIgnoreMacronsCaseAndPunctuation() {
        XCTAssertEqual(LatinText.answerKey("Fīliae, puellae!"), LatinText.answerKey("filiae puellae"))
        XCTAssertNotEqual(LatinText.answerKey("puellae filiae"), LatinText.answerKey("filiae puellae"))
    }
}

final class GreekTextTests: XCTestCase {
    /// Vectors produced by greek-tutor's pipeline/scripts/greek.py (Tests/make_fixtures.py).
    func testMatchesPipeline() throws {
        let data = try Data(contentsOf: fixture("greek_text.json"))
        let v = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        for (w, e) in v["lexKey"] as! [String: String] { XCTAssertEqual(GreekText.lexKey(w), e, w) }
        for (w, e) in v["bare"] as! [String: String] { XCTAssertEqual(GreekText.bare(w), e, w) }
        for (t, e) in v["answerKey"] as! [String: String] { XCTAssertEqual(GreekText.answerKey(t), e, t) }
        for (t, e) in v["words"] as! [String: [String]] { XCTAssertEqual(GreekText.words(t), e, t) }
    }

    func testAnswersIgnoreMacronsCaseAndPunctuationButNotAccents() {
        XCTAssertEqual(GreekText.answerKey("Ὁ Κῦρος ἔπεμψε."), GreekText.answerKey("ὁ κῦρος ἔπεμψε"))
        XCTAssertEqual(GreekText.answerKey("λῡ́ω"), GreekText.answerKey("λύω"))
        XCTAssertEqual(GreekText.answerKey("τὸν λόγον"), GreekText.answerKey("τόν λόγον"))
        XCTAssertEqual(GreekText.answerKey("ταῦτ' εἶπε"), GreekText.answerKey("ταῦτ’ εἶπε"))
        XCTAssertNotEqual(GreekText.answerKey("λογος"), GreekText.answerKey("λόγος"))
        XCTAssertNotEqual(GreekText.answerKey("ἡ"), GreekText.answerKey("ἠ"))
        XCTAssertNotEqual(GreekText.answerKey("τῇ"), GreekText.answerKey("τῆ"))
    }
}

final class FSRSTests: XCTestCase {
    /// Review histories from ancient-languages' pipeline/fsrs_check.py, the scheduler's Python twin.
    func testMatchesPythonTwin() throws {
        let data = try Data(contentsOf: fixture("fsrs.json"))
        let cases = try JSONSerialization.jsonObject(with: data) as! [[[String: Double]]]
        let fsrs = FSRS()
        for steps in cases {
            var memory: FSRS.Memory?
            for step in steps {
                let grade = FSRS.Grade(rawValue: Int(step["grade"]!))!
                memory = fsrs.review(memory, elapsedDays: step["days"]!, grade: grade)
                XCTAssertEqual(memory!.stability, step["stability"]!, accuracy: 1e-9)
                XCTAssertEqual(memory!.difficulty, step["difficulty"]!, accuracy: 1e-9)
                XCTAssertEqual(fsrs.interval(stability: memory!.stability), step["interval"]!)
            }
        }
    }

    func testCardStateReview() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var card = CardState(due: start, introduced: start)
        card = card.reviewed(.good, now: start)
        XCTAssertEqual(card.reps, 1)
        XCTAssertGreaterThan(card.due, start)
        let missed = card.reviewed(.again, now: card.due)
        XCTAssertEqual(missed.lapses, 1)
        XCTAssertEqual(missed.due.timeIntervalSince(card.due), FSRS().relearnDelay, accuracy: 1)
    }
}

final class StudyProgressTests: XCTestCase {
    private func card(stability: Double?, reps: Int) -> CardState {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        return CardState(memory: stability.map { FSRS.Memory(stability: $0, difficulty: 5) },
                         due: now, reps: reps, introduced: now)
    }

    func testStartedAndSolid() {
        var p = StudyProgress()
        p.add([nil])                                                    // not introduced
        p.add([card(stability: 3, reps: 2)])                            // started
        p.add([card(stability: 30, reps: 5)])                           // solid
        p.add([card(stability: 30, reps: 5), card(stability: 4, reps: 1)])   // one direction short
        p.add([card(stability: 25, reps: 4), nil])                      // other direction not yet shown
        p.add([], known: true)                                          // "I already know this"
        XCTAssertEqual(p, StudyProgress(total: 6, started: 5, solid: 2))
        XCTAssertEqual(StudyProgress.percent(p.solidFraction), "33%")
    }

    func testThreshold() {
        XCTAssertFalse(card(stability: 20.9, reps: 3).isSolid)
        XCTAssertTrue(card(stability: 21, reps: 3).isSolid)
        XCTAssertFalse(card(stability: nil, reps: 0).isStarted)
    }

    func testPercent() {
        XCTAssertEqual(StudyProgress.percent(0), "0%")
        XCTAssertEqual(StudyProgress.percent(0.001), "<1%")
        XCTAssertEqual(StudyProgress.percent(0.012), "1%")
        XCTAssertEqual(StudyProgress.percent(0.424), "42%")
        XCTAssertEqual(StudyProgress.percent(0.998), "99%")
        XCTAssertEqual(StudyProgress.percent(1), "100%")
        XCTAssertEqual(StudyProgress().solidFraction, 0)
    }
}

final class CourseProgressTests: XCTestCase {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("progress-\(UUID().uuidString).db")
    }

    /// A Latin Tutor progress.db from before StudyCore (schema version 1) keeps everything.
    func testMigratesLatinTutorVersion1() throws {
        let url = tempURL()
        let state = CardState(due: Date(timeIntervalSince1970: 1_800_000_000), reps: 3,
                              introduced: Date(timeIntervalSince1970: 1_799_000_000))
        let stateJSON = String(data: try JSONEncoder().encode(state), encoding: .utf8)!
        do {
            let old = try SQLiteDatabase(url: url, mode: .readWrite)
            try old.executeScript("""
                CREATE TABLE lesson_read (lesson INTEGER PRIMARY KEY, at INTEGER);
                CREATE TABLE cards_added (lesson INTEGER PRIMARY KEY, at INTEGER);
                CREATE TABLE card (id TEXT PRIMARY KEY, deck TEXT, lesson INTEGER, ord INTEGER, state TEXT);
                CREATE TABLE quiz_attempt (id INTEGER PRIMARY KEY, lesson INTEGER, at INTEGER,
                    correct INTEGER, total INTEGER, wrong TEXT, missed_kinds TEXT);
                CREATE TABLE day_count (day TEXT, deck TEXT, new INTEGER, reviewed INTEGER, PRIMARY KEY (day, deck));
                INSERT INTO lesson_read VALUES (1, 100), (2, 200);
                INSERT INTO cards_added VALUES (1, 100);
                INSERT INTO card VALUES ('v:1', 'vocabulary', 1, 0, NULL), ('g:7', 'grammar', 12, 3, NULL);
                INSERT INTO quiz_attempt VALUES (1, 2, 300, 9, 10, '["x"]', '{"forms":1}');
                INSERT INTO day_count VALUES ('2026-12-01', 'vocabulary', 5, 20);
                """)
            try old.execute("UPDATE card SET state = ? WHERE id = 'g:7'", [stateJSON])
        }
        let p = try CourseProgress(url: url)
        XCTAssertEqual(p.readUnits(), ["1", "2"])
        XCTAssertEqual(p.unitsWithCards(), ["1"])
        let cards = p.cards()
        XCTAssertEqual(cards.map(\.id), ["v:1", "g:7"])
        XCTAssertEqual(cards[1].unit, "12")
        XCTAssertEqual(cards[1].unitOrder, 12)
        XCTAssertEqual(cards[1].ord, 3)
        XCTAssertEqual(cards[1].state, state)
        XCTAssertTrue(cards[0].isNew)
        let attempt = try XCTUnwrap(p.attempts().first)
        XCTAssertEqual(attempt.unit, "2")
        XCTAssertEqual(attempt.wrong, ["x"])
        XCTAssertEqual(attempt.missedKinds, ["forms": 1])
        XCTAssertEqual(p.bestScores(), ["2": 0.9])
        XCTAssertEqual(p.studyDays(), ["2026-12-01"])
        // opening again doesn't migrate twice
        XCTAssertEqual(try CourseProgress(url: url).cards().count, 2)
    }

    func testFreshFile() throws {
        let p = try CourseProgress(url: tempURL())
        p.addCards(unit: "w02", order: 2, [("v:a", CourseProgress.Deck("vocabulary")), ("g:b", CourseProgress.Deck("grammar"))])
        p.addCards(unit: "nh:1", order: 81, [("v:c", CourseProgress.Deck("vocabulary"))])
        p.markRead(unit: "w02")
        XCTAssertEqual(p.cards(unit: "w02").map(\.id), ["v:a", "g:b"])
        XCTAssertEqual(p.cards(deck: CourseProgress.Deck("vocabulary")).map(\.unit), ["w02", "nh:1"])
        XCTAssertEqual(p.readUnits(), ["w02"])
        p.reset()
        XCTAssertTrue(p.cards().isEmpty)
    }
}

final class StudyQueueTests: XCTestCase {
    let vocab = CourseProgress.Deck("vocabulary"), grammar = CourseProgress.Deck("grammar")

    private func queue(newPerDay: Int, _ p: CourseProgress) -> StudyQueue {
        StudyQueue(progress: p, pace: Pace(id: "t", title: "T", months: 1, newCardsPerDay: newPerDay),
                   decks: [(vocab, 1), (grammar, 1)])
    }

    private func progress() throws -> CourseProgress {
        try CourseProgress(url: FileManager.default.temporaryDirectory.appendingPathComponent("q-\(UUID().uuidString).db"))
    }

    func testNewCardsSplitLikeLatinTutor() throws {
        let p = try progress()
        for n in [7, 10, 20, 1] {
            let q = queue(newPerDay: n, p)
            XCTAssertEqual(q.newLimit(vocab), (n + 1) / 2, "\(n)")
            XCTAssertEqual(q.newLimit(grammar), n / 2, "\(n)")
        }
        let weighted = StudyQueue(progress: p, pace: Pace(id: "t", title: "T", months: 1, newCardsPerDay: 10),
                                  decks: [(vocab, 2), (grammar, 1), (CourseProgress.Deck("idiom"), 1)])
        XCTAssertEqual([vocab, grammar, CourseProgress.Deck("idiom")].map(weighted.newLimit), [5, 3, 2])
        XCTAssertEqual(weighted.newLimit(CourseProgress.Deck("other")), 0)
    }

    func testOrder() throws {
        let p = try progress()
        p.addCards(unit: "2", order: 2, [("g:2", grammar), ("v:2", vocab)])
        p.addCards(unit: "1", order: 1, [("g:1", grammar), ("v:1", vocab)])
        let q = queue(newPerDay: 10, p)
        // new cards: unit order, then vocabulary before grammar
        XCTAssertEqual(q.next([vocab, grammar])?.id, "v:1")
        XCTAssertEqual(q.next([vocab, grammar], excluding: ["v:1"])?.id, "g:1")
        XCTAssertEqual(q.counts([vocab, grammar]).new, 4)
        // a due card comes before any new one
        let now = Date()
        var c = try XCTUnwrap(p.cards(unit: "2").first { $0.id == "v:2" })
        c.state = CardState(due: now.addingTimeInterval(-60), introduced: now)
        p.save(c)
        XCTAssertEqual(q.next([vocab, grammar], now: now)?.id, "v:2")
        XCTAssertEqual(q.counts([vocab, grammar], now: now).due, 1)
        // limits: after a day's new vocabulary, only grammar is new
        for _ in 0..<5 { p.count(vocab, new: true, now: now) }
        XCTAssertEqual(q.next([vocab], excluding: ["v:2"], now: now)?.id, nil)
    }

    func testPace() {
        let latinMedium = Pace(id: "medium", title: "Medium", months: 8, newCardsPerDay: 10)
        XCTAssertEqual(latinMedium.reviewsPerDay, 100)
        XCTAssertEqual(latinMedium.unitEvery(units: 79), "2 study days")
        XCTAssertEqual(Pace(id: "f", title: "F", months: 4, newCardsPerDay: 20).unitEvery(units: 79), "day")
    }
}

final class LexiconReaderTests: XCTestCase {
    func testResolveAndForms() throws {
        let reader = try LexiconReader(url: fixture("lexicon.db"))
        let r = reader.resolve(lemmaKey: "silua")
        XCTAssertEqual(r.entries.map(\.dictionary), ["dooge", "lewis"])
        XCTAssertEqual(r.entries.first?.html, "<b>silva</b>, <i>forest</i>")
        XCTAssertEqual(r.shortDefinitions.first?.text, "forest")
        let forms = reader.readings(formKey: LatinText.key("silvae"))
        XCTAssertEqual(forms.map(\.features), ["fem gen sg", "fem nom/voc pl"])
        XCTAssertEqual(reader.meta("build"), "test")
        XCTAssertTrue(reader.resolve(lemmaKey: "nothing").entries.isEmpty)
    }
}

final class ParseFormatterTests: XCTestCase {
    func testMorpheus() {
        XCTAssertEqual(ParseFormatter.morpheus("fem nom/voc pl"), "feminine · nominative/vocative · plural")
        XCTAssertEqual(ParseFormatter.morpheusShort("imperf ind act 2nd pl"), "imperf. ind. act. 2nd plur.")
        XCTAssertEqual(ParseFormatter.morpheusShort("masc gen sg"), "masc. gen. sing.")
    }

    func testAGDT() {
        XCTAssertEqual(ParseFormatter.describe("v3spia---"), "verb · 3rd person · singular · present · indicative · active")
    }
}
