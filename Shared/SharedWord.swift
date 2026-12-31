import Foundation

/// The one thing the widget needs from the planner: the word for the year.
/// A widget cannot wait for iCloud, so the app leaves the word in a small space that both can read.
enum SharedWord {
    private static var store: UserDefaults? { UserDefaults(suiteName: "group.com.annemarie0526.MyPlanner") }

    static var current: String {
        get { store?.string(forKey: "word") ?? "" }
        set { store?.set(newValue, forKey: "word") }
    }
}
