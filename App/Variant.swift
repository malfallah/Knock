/// The two versions of the app. The only difference is what locks the apps.
enum Variant {
    #if FOQOS
    static let usesFoqos = true
    static let name = "Coach + Foqos"
    static let urlScheme = "timecoachfoqos"
    #else
    static let usesFoqos = false
    static let name = "Time Coach"
    static let urlScheme = "timecoach"
    #endif
}
