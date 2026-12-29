import ClaudeUsageBarCore
import Testing

@Suite("Tuning")
struct TuningTests {
    static let tuning = Tuning(
        refreshInterval: .seconds(60),
        requestTimeout: .seconds(30),
        rateLimitBackoffLimit: .seconds(900),
    )

    @Test
    func `the default polls every five minutes and gives a request thirty seconds`() {
        #expect(Tuning.default.refreshInterval == .seconds(300))
        #expect(Tuning.default.requestTimeout == .seconds(30))
    }

    @Test
    func `the default backs off a rate limit for at most an hour`() {
        #expect(Tuning.default.rateLimitBackoffLimit == .seconds(60 * 60))
    }

    @Test
    func `without a rate limit the next refresh is one interval away`() {
        #expect(Self.tuning.nextRefreshDelay(rateLimitStreak: 0, retryAfter: nil) == .seconds(60))
    }

    @Test(arguments: [(1, 120), (2, 240), (3, 480), (4, 900), (10, 900), (Int.max, 900)])
    func `each rate limit in a row doubles the wait, up to the limit`(streak: Int, seconds: Int) {
        #expect(Self.tuning.nextRefreshDelay(rateLimitStreak: streak, retryAfter: nil)
            == .seconds(seconds))
    }

    /// The endpoint answers 429 with `Retry-After: 0` (observed 2026-12-08), so a
    /// Retry-After only ever lengthens the doubled wait, never shortens it.
    @Test(arguments: [
        (1, 300, 300), (1, 0, 120), (3, 0, 480), (1, 10, 120), (3, 300, 480), (1, 901, 900),
    ])
    func `a Retry-After is a floor under the doubled wait, within the limit`(
        streak: Int,
        given: Int,
        seconds: Int,
    ) {
        #expect(Self.tuning.nextRefreshDelay(rateLimitStreak: streak, retryAfter: .seconds(given))
            == .seconds(seconds))
    }
}
