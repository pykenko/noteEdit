import AppKit

extension Notification.Name {
    static let preferencesChanged = Notification.Name("noteEdit.preferencesChanged")
}

/// All user settings, including themes. Every change is saved and broadcast to open editors.
final class Preferences: ObservableObject {
    static let shared = Preferences()
    static let defaultFontSize = 14.0
    private let d = UserDefaults.standard

    @Published var customThemes: [Theme] {
        didSet { save(try? JSONEncoder().encode(customThemes), "customThemes") }
    }
    @Published var themeID: String { didSet { save(themeID, "themeID") } }
    @Published var lightThemeID: String { didSet { save(lightThemeID, "lightThemeID") } }
    @Published var darkThemeID: String { didSet { save(darkThemeID, "darkThemeID") } }
    @Published var matchSystem: Bool { didSet { save(matchSystem, "matchSystem") } }
    /// Empty means the system monospaced font.
    @Published var fontFamily: String { didSet { save(fontFamily, "fontFamily") } }
    @Published var fontSize: Double { didSet { save(fontSize, "fontSize") } }
    @Published var lineSpacing: Double { didSet { save(lineSpacing, "lineSpacing") } }
    @Published var tabWidth: Int { didSet { save(tabWidth, "tabWidth") } }
    @Published var lineNumbers: Bool { didSet { save(lineNumbers, "lineNumbers") } }
    @Published var wordWrap: Bool { didSet { save(wordWrap, "wordWrap") } }
    @Published var statusBar: Bool { didSet { save(statusBar, "statusBar") } }
    @Published var highlightLine: Bool { didSet { save(highlightLine, "highlightLine") } }
    @Published var spellCheck: Bool { didSet { save(spellCheck, "spellCheck") } }
    @Published private(set) var systemIsDark = false

    private var appearanceObserver: NSKeyValueObservation?

    private init() {
        d.register(defaults: [
            "themeID": "builtin.paper", "lightThemeID": "builtin.paper", "darkThemeID": "builtin.ink",
            "matchSystem": true, "fontFamily": "", "fontSize": Self.defaultFontSize, "lineSpacing": 0.3,
            "tabWidth": 4, "lineNumbers": true, "wordWrap": true, "statusBar": true,
            "highlightLine": true, "spellCheck": false,
        ])
        customThemes = d.data(forKey: "customThemes").flatMap { try? JSONDecoder().decode([Theme].self, from: $0) } ?? []
        themeID = d.string(forKey: "themeID")!
        lightThemeID = d.string(forKey: "lightThemeID")!
        darkThemeID = d.string(forKey: "darkThemeID")!
        matchSystem = d.bool(forKey: "matchSystem")
        fontFamily = d.string(forKey: "fontFamily")!
        fontSize = min(max(d.double(forKey: "fontSize"), 8), 72)
        lineSpacing = d.double(forKey: "lineSpacing")
        tabWidth = min(max(d.integer(forKey: "tabWidth"), 1), 16)
        lineNumbers = d.bool(forKey: "lineNumbers")
        wordWrap = d.bool(forKey: "wordWrap")
        statusBar = d.bool(forKey: "statusBar")
        highlightLine = d.bool(forKey: "highlightLine")
        spellCheck = d.bool(forKey: "spellCheck")

        // Set directly: broadcasting here would re-enter `shared` while it is still being created.
        systemIsDark = Self.isDark(NSApp)
        appearanceObserver = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] app, _ in
            let dark = Self.isDark(app)
            guard let self, self.systemIsDark != dark else { return }
            self.systemIsDark = dark
            NotificationCenter.default.post(name: .preferencesChanged, object: nil)
        }
    }

    private static func isDark(_ app: NSApplication) -> Bool {
        app.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    private func save(_ value: Any?, _ key: String) {
        d.set(value, forKey: key)
        NotificationCenter.default.post(name: .preferencesChanged, object: nil)
    }

    // MARK: Themes

    var allThemes: [Theme] { Theme.builtIn + customThemes }
    var theme: Theme {
        let id = matchSystem ? (systemIsDark ? darkThemeID : lightThemeID) : themeID
        return allThemes.first { $0.id == id } ?? Theme.builtIn[systemIsDark ? 6 : 1]
    }

    /// Picking a theme always shows it right away. While matching the system, the pick is
    /// remembered for the current light/dark mode.
    func select(_ id: String) {
        if matchSystem {
            if systemIsDark { darkThemeID = id } else { lightThemeID = id }
        } else {
            themeID = id
        }
    }

    func cycleTheme() {
        let all = allThemes
        let i = all.firstIndex { $0.id == theme.id } ?? 0
        select(all[(i + 1) % all.count].id)
    }

    func addCustom(_ source: Theme, name: String) {
        var t = source
        t.id = "custom." + UUID().uuidString
        t.name = name
        customThemes.append(t)
        select(t.id)
    }

    func isCustom(_ t: Theme) -> Bool { customThemes.contains { $0.id == t.id } }

    func update(_ t: Theme) {
        guard let i = customThemes.firstIndex(where: { $0.id == t.id }) else { return }
        customThemes[i] = t
    }

    func delete(_ t: Theme) {
        customThemes.removeAll { $0.id == t.id }
        if themeID == t.id { themeID = "builtin.paper" }
        if lightThemeID == t.id { lightThemeID = "builtin.paper" }
        if darkThemeID == t.id { darkThemeID = "builtin.ink" }
    }

    // MARK: Font

    var font: NSFont {
        let size = CGFloat(fontSize)
        if !fontFamily.isEmpty,
           let f = NSFontManager.shared.font(withFamily: fontFamily, traits: [], weight: 5, size: size) { return f }
        return .monospacedSystemFont(ofSize: size, weight: .regular)
    }
    func zoom(_ delta: Double) { fontSize = min(max(fontSize + delta, 8), 72) }
}
