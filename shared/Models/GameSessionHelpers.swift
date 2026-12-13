import Foundation

// Shared 1-second repeating timer used by every game's ViewModel to drive `state.timerSeconds`.
// The ViewModel still owns `state.isTimerActive`/`state.timerSeconds` (they're part of each
// game's persisted/undoable state); this just wraps the Timer scheduling that was previously
// copy-pasted identically into GameViewModel, BeecellViewModel, and SpiderViewModel.
final class GameTimer {
    private var timer: Timer?

    func start(isActive: () -> Bool, setActive: (Bool) -> Void, tick: @escaping () -> Void) {
        guard !isActive() else { return }
        setActive(true)
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in tick() }
    }

    func stop(setActive: (Bool) -> Void) {
        timer?.invalidate()
        timer = nil
        setActive(false)
    }

    // Safety net for callers that never call stop() before releasing their GameTimer —
    // Timer.scheduledTimer's repeating block strongly retains whatever `tick` captures,
    // so a leaked, still-firing timer would otherwise keep that alive indefinitely too.
    deinit {
        timer?.invalidate()
    }
}

// Bounded undo history shared by every game's ViewModel — caps at `capacity` snapshots,
// dropping the oldest once full.
struct UndoStack<State> {
    private var stack: [State] = []
    private let capacity: Int

    init(capacity: Int = 100) {
        self.capacity = capacity
    }

    var isEmpty: Bool { stack.isEmpty }
    var states: [State] { stack }

    mutating func push(_ state: State) {
        stack.append(state)
        if stack.count > capacity {
            stack.removeFirst()
        }
    }

    mutating func pop() -> State? {
        stack.isEmpty ? nil : stack.removeLast()
    }

    mutating func removeAll() {
        stack.removeAll()
    }
}

// Every dice roll that shapes a game goes through here: solitaire deals, and Honeycomb's
// rule roulette, first move, Chaos, opponent decks and AI tie-breaks. The app never sets
// `seeded`, so players get the system's randomness exactly as before; the overnight monkey
// test (mac/Monkey) sets it so any game it plays can be replayed exactly from a seed.
// (Honeycomb's AI runs on a background queue in the app, which is fine: with `seeded` nil
// nothing here is shared.)
enum GameDice {
    static var seeded: SplitMix64?

    private static func roll<T>(_ seededRoll: (inout SplitMix64) -> T, otherwise systemRoll: () -> T) -> T {
        guard var rng = seeded else { return systemRoll() }
        let value = seededRoll(&rng)
        seeded = rng
        return value
    }

    static func int(in range: Range<Int>) -> Int {
        roll({ Int.random(in: range, using: &$0) }, otherwise: { Int.random(in: range) })
    }

    static func double(in range: Range<Double>) -> Double {
        roll({ Double.random(in: range, using: &$0) }, otherwise: { Double.random(in: range) })
    }

    static func bool() -> Bool {
        roll({ Bool.random(using: &$0) }, otherwise: { Bool.random() })
    }

    static func uint64() -> UInt64 {
        roll({ $0.next() }, otherwise: { UInt64.random(in: UInt64.min...UInt64.max) })
    }

    static func element<T>(of items: [T]) -> T? {
        roll({ items.randomElement(using: &$0) }, otherwise: { items.randomElement() })
    }

    static func shuffled<T>(_ items: [T]) -> [T] {
        roll({ items.shuffled(using: &$0) }, otherwise: { items.shuffled() })
    }

    static func shuffle<T>(_ items: inout [T]) {
        items = shuffled(items)
    }
}

// Pause between Autocomplete's card moves (the animation pace). Only the monkey test changes
// it, to 0, so it can run thousands of autocompletes a night without waiting on the clock.
enum AutoplayPacing {
    static var stepDelay: TimeInterval = 0.15
}

// Smart Drop Detection: when a player drags a stack, the tapped card might not be the one
// they meant to grab (e.g. grabbing a 10♠ sitting just above the 9♥ they actually wanted).
// Rather than rejecting the whole drop, this finds the longest suffix of the dragged stack —
// trimming cards off the grabbed end, never the bottom — that is a legal move onto the
// target. Trimmed leading cards are simply left behind in the source pile (never removed),
// so nothing needs to visually "snap back": the drag overlay resets and the untouched cards
// are exactly where they always were.
enum SmartDrop {
    static func resolve(cards: [Card], isValidMove: ([Card]) -> Bool) -> [Card]? {
        guard !cards.isEmpty else { return nil }
        for start in 0..<cards.count {
            let suffix = Array(cards[start...])
            if isValidMove(suffix) {
                return suffix
            }
        }
        return nil
    }
}

// Shared win-condition check: the foundation pile count reaching the target total, and the
// game not already marked won. Each ViewModel still owns its own win-completion side effects
// (stopTimer/recordWin/playSound/score adjustments) since those differ per game.
enum WinDetection {
    static func hasWon(foundationCardCount: Int, totalCards: Int, alreadyWon: Bool) -> Bool {
        foundationCardCount == totalCards && !alreadyWon
    }
}

// Point Highlights: a transient "+N"/"-N" (or "+$0.50"/"-$5.00" in Vegas mode) popup
// flashed over the specific card responsible for a score change. Each ViewModel
// (Klondike/Beecell/Spider) holds one of these directly as a plain `var` — not part of
// its Codable state struct, same precedent as `isAutoplayRunning`/`isStuck` — and clears
// it after a short delay via a generation counter, the same stale-callback guard used
// for `aiMoveGeneration` in Honeycomb's HoneycombViewModel.
public struct CardPointPopup: Equatable {
    public let cardId: UUID
    public let displayText: String   // e.g. "+10", "-15", "+$0.50" — already formatted
    public let isPositive: Bool      // drives popup color (green vs red)

    public init(cardId: UUID, displayText: String, isPositive: Bool) {
        self.cardId = cardId
        self.displayText = displayText
        self.isPositive = isPositive
    }
}
