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
