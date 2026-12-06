/// Which Waldo this build is. Waldo Lite (`make app LITE=1`) has only Translate /
/// Correct and Rephrase: the chat, Explain and web search aren't compiled in.
enum Edition {
    #if WALDO_LITE
    static let isLite = true
    static let appName = "Waldo Lite"
    #else
    static let isLite = false
    static let appName = "Waldo"
    #endif
}
