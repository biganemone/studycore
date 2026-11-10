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
