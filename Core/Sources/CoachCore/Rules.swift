/// The rules. The app shows them and cannot change them.
public enum Rules {
    public static let minutesPerDay = 30
    public static let passesPerDay = 3
    public static let longestPass = 10
    public static let waitBetweenPasses = 15
    /// After this many questions the gatekeeper must decide.
    public static let questions = 2
    /// The most for a reason that was already used today, after staying too
    /// long earlier today, or when the gatekeeper cannot answer.
    public static let shortPass = 5
    public static let emergencyMinutes = 5

    /// Minutes after midnight: 10:30 PM and 6:30 AM. The new day starts when
    /// bedtime ends.
    public static let bedtimeStart = 22 * 60 + 30
    public static let bedtimeEnd = 6 * 60 + 30

    /// Seconds past the end of a pass that still count as leaving on time.
    public static let grace = 60.0
    public static let challenges = [7, 14, 30]
}
