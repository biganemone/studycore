import Foundation

/// How fast to work through a course: new cards a day, with a ceiling on reviews so that a
/// missed week doesn't become a wall of cards. Each app declares its paces from its course's
/// size (Latin Tutor: 4, 8 or 12 months).
public struct Pace: Identifiable, Hashable, Sendable {
    public let id: String            // saved in settings: "fast", "medium", "leisurely"
    public let title: String
    public let months: Int
    public let newCardsPerDay: Int
    public let reviewsPerDay: Int

    public init(id: String, title: String, months: Int, newCardsPerDay: Int, reviewsPerDay: Int? = nil) {
        self.id = id; self.title = title; self.months = months
        self.newCardsPerDay = newCardsPerDay
        self.reviewsPerDay = reviewsPerDay ?? newCardsPerDay * 10
    }

    /// Study days a unit gets at this pace: "day", or "3 study days".
    public func unitEvery(units: Int, studyDaysPerWeek: Double = 5) -> String {
        let days = Double(months) * 52 / 12 * studyDaysPerWeek / Double(max(units, 1))
        return days < 1.5 ? "day" : String(format: "%.0f study days", days.rounded())
    }
}

/// Picks the next card: due reviews first (the longest overdue first), then new cards in course
/// order (unit, then deck, then the card's place in its unit), within the day's limits.
///
/// The day's new cards are shared among the decks by weight, rounding in favour of the earlier
/// decks: with vocabulary and grammar weighted equally, 7 new cards are 4 + 3.
public struct StudyQueue {
    public let progress: CourseProgress
    public let pace: Pace
    /// The course's decks, in order, with their shares of the new cards.
    public let decks: [(deck: CourseProgress.Deck, weight: Double)]

    public init(progress: CourseProgress, pace: Pace, decks: [(deck: CourseProgress.Deck, weight: Double)]) {
        self.progress = progress; self.pace = pace; self.decks = decks
    }

    /// New cards a day for one deck.
    public func newLimit(_ deck: CourseProgress.Deck) -> Int {
        let total = pace.newCardsPerDay
        let weights = decks.map { max($0.weight, 0) }
        let sum = weights.reduce(0, +)
        guard sum > 0, let index = decks.firstIndex(where: { $0.deck == deck }) else { return 0 }
        let exact = weights.map { Double(total) * $0 / sum }
        var shares = exact.map { Int($0.rounded(.down)) }
        var left = total - shares.reduce(0, +)
        // the remainder goes to the largest fractions, earlier decks first on ties
        for i in exact.indices.sorted(by: { (exact[$0] - Double(shares[$0]), -$0) > (exact[$1] - Double(shares[$1]), -$1) })
        where left > 0 {
            shares[i] += 1; left -= 1
        }
        return shares[index]
    }

    /// Cards due and new cards left today, within the limits.
    public func counts(_ chosen: [CourseProgress.Deck], now: Date = Date()) -> (due: Int, new: Int) {
        var due = 0, new = 0
        for deck in chosen {
            let cards = progress.cards(deck: deck)
            let today = progress.today(deck, now: now)
            due += min(cards.filter { ($0.state?.due ?? .distantFuture) <= now }.count,
                       max(pace.reviewsPerDay - today.reviewed, 0))
            new += min(cards.filter(\.isNew).count, max(newLimit(deck) - today.new, 0))
        }
        return (due, new)
    }

    public func next(_ chosen: [CourseProgress.Deck], excluding: Set<String> = [], now: Date = Date()) -> CourseProgress.Card? {
        var due: [CourseProgress.Card] = []
        var new: [CourseProgress.Card] = []
        for deck in chosen {
            let today = progress.today(deck, now: now)
            let cards = progress.cards(deck: deck).filter { !excluding.contains($0.id) }
            if today.reviewed < pace.reviewsPerDay {
                due += cards.filter { ($0.state?.due ?? .distantFuture) <= now }
            }
            if today.new < newLimit(deck) {
                new += cards.filter(\.isNew)
            }
        }
        if let d = due.min(by: { ($0.state?.due ?? now) < ($1.state?.due ?? now) }) { return d }
        let rank = Dictionary(decks.enumerated().map { ($1.deck, $0) }, uniquingKeysWith: { a, _ in a })
        return new.min {
            ($0.unitOrder, rank[$0.deck] ?? .max, $0.ord) < ($1.unitOrder, rank[$1.deck] ?? .max, $1.ord)
        }
    }

    /// When the next card falls due, if none is due now.
    public func nextDue(_ chosen: [CourseProgress.Deck], now: Date = Date()) -> Date? {
        chosen.flatMap { progress.cards(deck: $0) }.compactMap(\.state?.due).filter { $0 > now }.min()
    }
}
