/// Answers to questions that the window asks each time it is drawn, which is every second and at every key.
/// Whoever changes what an answer depends on calls `clear`.
public struct Remembered<Question: Hashable, Answer> {
    /// Enough for a list, or for the words typed into the search. After that it starts over.
    static var most: Int { 500 }

    private var answers: [Question: Answer] = [:]
    /// How often there was no answer yet.
    public private(set) var asked = 0

    public init() {}

    public mutating func answer(to question: Question, _ work: () -> Answer) -> Answer {
        if let known = answers[question] { return known }
        let new = work()
        if answers.count >= Self.most { answers = [:] }
        answers[question] = new
        asked += 1
        return new
    }

    public mutating func clear() { answers = [:] }
}
