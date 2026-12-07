import Foundation

/// A flashcard's scheduling state: its FSRS memory and when it next comes due.
public struct CardState: Codable, Hashable {
    public var memory: FSRS.Memory?
    public var due: Date
    public var lastReview: Date?
    public var reps = 0
    public var lapses = 0
    public var introduced: Date
    /// Where the card was introduced from (a token, a quiz item…), for its example line.
    public var exampleToken: Int?

    public init(memory: FSRS.Memory? = nil, due: Date, lastReview: Date? = nil, reps: Int = 0, lapses: Int = 0,
                introduced: Date, exampleToken: Int? = nil) {
        self.memory = memory
        self.due = due
        self.lastReview = lastReview
        self.reps = reps
        self.lapses = lapses
        self.introduced = introduced
        self.exampleToken = exampleToken
    }

    /// The state after answering `grade` at `now`.
    public func reviewed(_ grade: FSRS.Grade, now: Date = Date(), scheduler: FSRS = FSRS()) -> CardState {
        var next = self
        let elapsed = lastReview.map { now.timeIntervalSince($0) / 86_400 } ?? 0
        let memory = scheduler.review(self.memory, elapsedDays: elapsed, grade: grade)
        next.memory = memory
        next.due = scheduler.due(after: memory, grade: grade, now: now)
        next.lastReview = now
        next.reps += 1
        if grade == .again && self.memory != nil { next.lapses += 1 }
        return next
    }
}

/// Cards a deck has shown on one day.
public struct DayCount: Codable, Hashable {
    public var new = 0
    public var reviewed = 0     // all cards answered (new ones included), first answer each
    public init(new: Int = 0, reviewed: Int = 0) { self.new = new; self.reviewed = reviewed }
}

// MARK: - Progress

extension CardState {
    /// The stability (days until the chance of recall falls to 90%) at which a card counts as
    /// solid: three weeks, the usual line between young and mature cards. A lapse cuts a card's
    /// stability, so a word you forget stops being solid until you relearn it.
    public static let solidStability: Double = 21

    /// Answered at least once.
    public var isStarted: Bool { reps > 0 }

    /// Remembered well enough to hold for three weeks without review.
    public var isSolid: Bool { (memory?.stability ?? 0) >= Self.solidStability }
}

/// How far along a set of items is: a deck's words, a course's quiz items.
///
/// - **Started**: at least one of the item's cards has been answered.
/// - **Solid**: every one of the item's cards is solid (`CardState.isSolid`), so a word asked
///   both ways needs both. An item marked as already known counts as started and solid.
public struct StudyProgress: Hashable {
    public var total = 0
    public var started = 0
    public var solid = 0

    public init(total: Int = 0, started: Int = 0, solid: Int = 0) {
        self.total = total; self.started = started; self.solid = solid
    }

    /// Counts one item from its cards, `nil` for a card not yet introduced.
    public mutating func add(_ cards: [CardState?], known: Bool = false) {
        total += 1
        if known { started += 1; solid += 1; return }
        if cards.contains(where: { $0?.isStarted ?? false }) { started += 1 }
        if !cards.isEmpty, cards.allSatisfy({ $0?.isSolid ?? false }) { solid += 1 }
    }

    public var startedFraction: Double { total == 0 ? 0 : Double(started) / Double(total) }
    public var solidFraction: Double { total == 0 ? 0 : Double(solid) / Double(total) }

    /// "42%"; "<1%" for any start at all, and "100%" only when complete, so a percentage
    /// never hides the first word or the last one.
    public static func percent(_ fraction: Double) -> String {
        if fraction <= 0 { return "0%" }
        if fraction >= 1 { return "100%" }
        let p = Int((fraction * 100).rounded())
        return p < 1 ? "<1%" : "\(min(p, 99))%"
    }
}
