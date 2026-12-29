/// Every number someone might want to tweak, in one place (`designing-core-logic`).
public struct Tuning: Sendable, Equatable {
    /// The shipped values, in seconds; the properties below say why each is what it is.
    private enum ShippedSeconds {
        static let refreshInterval = 300
        static let requestTimeout = 30
        static let secondsPerMinute = 60
        static let minutesPerHour = 60
        static let rateLimitBackoffLimit = minutesPerHour * secondsPerMinute
    }

    /// Each 429 in a row multiplies the wait by this.
    private static let backoffFactor = 2

    /// Every value as shipped.
    public static let `default` = Self(
        refreshInterval: .seconds(ShippedSeconds.refreshInterval),
        requestTimeout: .seconds(ShippedSeconds.requestTimeout),
        rateLimitBackoffLimit: .seconds(ShippedSeconds.rateLimitBackoffLimit),
    )

    /// How long the menu bar waits between refreshes. Five minutes keeps the number
    /// fresh enough for a weekly and a five-hour window while sending the undocumented
    /// endpoint about 288 requests a day; one-minute polling ran into its rate limit.
    public var refreshInterval: Duration

    /// How long one request may take before it counts as unreachable. Shorter than the
    /// refresh interval, so a hung request never overlaps the next refresh.
    public var requestTimeout: Duration

    /// The longest wait between refreshes while the endpoint answers 429. Asking every
    /// minute through a rate limit kept it from ever lifting (observed 2026-12-08), and
    /// a `Retry-After` of 2215 seconds (observed 2026-12-24) needs an hour to be honored.
    public var rateLimitBackoffLimit: Duration

    public init(
        refreshInterval: Duration,
        requestTimeout: Duration,
        rateLimitBackoffLimit: Duration,
    ) {
        self.refreshInterval = refreshInterval
        self.requestTimeout = requestTimeout
        self.rateLimitBackoffLimit = rateLimitBackoffLimit
    }

    /// How long to wait before the next refresh, after `rateLimitStreak` rate-limited
    /// refreshes in a row (0 when the last one was not rate limited).
    ///
    /// Each 429 in a row doubles ``refreshInterval``. The server's `retryAfter` only ever
    /// lengthens that wait, never shortens it: the endpoint answers 429 with
    /// `Retry-After: 0` (observed 2026-12-08), which taken at its word would mean no
    /// backoff at all. The wait never exceeds ``rateLimitBackoffLimit``.
    public func nextRefreshDelay(rateLimitStreak: Int, retryAfter: Duration?) -> Duration {
        guard rateLimitStreak > 0 else {
            return refreshInterval
        }
        var delay = refreshInterval
        var doublings = 0
        while doublings < rateLimitStreak, delay < rateLimitBackoffLimit {
            delay *= Self.backoffFactor
            doublings += 1
        }
        return min(max(delay, retryAfter ?? .zero), rateLimitBackoffLimit)
    }
}
