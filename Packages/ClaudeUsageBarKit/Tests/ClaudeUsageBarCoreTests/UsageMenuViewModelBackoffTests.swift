import ClaudeUsageBarCore
import Foundation
import Testing

/// How the polling loop backs off while the endpoint answers 429, built on
/// `UsageMenuViewModelTests`' harness. The delay arithmetic itself is `TuningTests`'.
@MainActor
@Suite("UsageMenuViewModel backoff")
struct UsageMenuViewModelBackoffTests {
    typealias Base = UsageMenuViewModelTests

    static let success = Base.okResponses[0]

    static func rateLimited(retryAfter: String?) -> Result<UsageResponse, UsageError> {
        .success(UsageResponse(statusCode: 429, body: Data(), retryAfterHeader: retryAfter))
    }

    @Test
    func `a rate-limited refresh is published with the wait the server asked for`() async {
        let model = Base.model(Base.harness(responses: [Self.rateLimited(retryAfter: "120")]))
        await model.refresh()
        #expect(model.state.failure == .rateLimited(retryAfter: .seconds(120)))
    }

    @Test
    func `run backs off while rate limited, and returns to the interval after a success`() async {
        let limited = Self.rateLimited(retryAfter: nil)
        let harness = Base.harness(responses: [limited, limited, limited, Self.success])
        let clock = StepClock(sleepsBeforeStopping: 4)
        await Base.model(harness, clock: clock).run()
        #expect(clock.sleeps == [
            .seconds(600), .seconds(20 * 60), .seconds(40 * 60), .seconds(300), .seconds(300),
        ])
    }

    @Test
    func `run waits as long as the server's Retry-After asks`() async {
        let harness = Base.harness(responses: [Self.rateLimited(retryAfter: "2220"), Self.success])
        let clock = StepClock(sleepsBeforeStopping: 1)
        await Base.model(harness, clock: clock).run()
        #expect(clock.sleeps == [.seconds(37 * 60), .seconds(300)])
    }

    @Test
    func `run still backs off when the server says Retry-After 0`() async {
        let harness = Base.harness(responses: [Self.rateLimited(retryAfter: "0")])
        let clock = StepClock(sleepsBeforeStopping: 2)
        await Base.model(harness, clock: clock).run()
        #expect(clock.sleeps == [.seconds(600), .seconds(20 * 60), .seconds(40 * 60)])
    }

    @Test
    func `another failure ends the rate-limit streak`() async {
        let limited = Self.rateLimited(retryAfter: nil)
        let harness = Base.harness(responses: [limited, .failure(.unreachable), limited])
        let clock = StepClock(sleepsBeforeStopping: 2)
        await Base.model(harness, clock: clock).run()
        #expect(clock.sleeps == [.seconds(600), .seconds(300), .seconds(600)])
    }
}
