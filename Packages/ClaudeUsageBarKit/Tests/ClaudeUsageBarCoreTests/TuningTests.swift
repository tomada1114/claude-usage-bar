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
    func `the default polls every minute and gives a request thirty seconds`() {
        #expect(Tuning.default.refreshInterval == .seconds(60))
        #expect(Tuning.default.requestTimeout == .seconds(30))
    }

    @Test
    func `the default backs off a rate limit for at most fifteen minutes`() {
        #expect(Tuning.default.rateLimitBackoffLimit == .seconds(900))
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

    @Test(arguments: [(300, 300), (10, 60), (901, 900)])
    func `a Retry-After is honored within the interval and the limit`(given: Int, seconds: Int) {
        #expect(Self.tuning.nextRefreshDelay(rateLimitStreak: 1, retryAfter: .seconds(given))
            == .seconds(seconds))
    }
}
