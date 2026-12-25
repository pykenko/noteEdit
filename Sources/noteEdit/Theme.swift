import AppKit

/// A colour theme. Colours are "#RRGGBB" strings so themes export as readable JSON.
struct Theme: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var background: String
    var text: String
    var selection: String
    var currentLine: String
    var lineNumber: String
    var accent: String

    /// Derived from the background, so custom themes always get matching window chrome.
    var isDark: Bool { NSColor(hex: background)?.isDark ?? false }
    var isValid: Bool {
        [background, text, selection, currentLine, lineNumber, accent].allSatisfy { NSColor(hex: $0) != nil }
    }

    private init(_ name: String, _ bg: String, _ text: String, _ sel: String, _ line: String, _ num: String, _ accent: String) {
        id = "builtin." + name.lowercased().replacingOccurrences(of: " ", with: "-")
        self.name = name
        background = bg; self.text = text; selection = sel
        currentLine = line; lineNumber = num; self.accent = accent
    }

    static let builtIn: [Theme] = [
        Theme("Daylight",        "#FFFFFF", "#1F2328", "#B9DBFF", "#F3F6FA", "#A0A8B2", "#0A6CFF"),
        Theme("Paper",           "#FBF7EF", "#3A342B", "#F3D9A4", "#F4EDDF", "#B3A78F", "#D9772B"),
        Theme("Sepia",           "#F1E4CB", "#4E3B27", "#DDBF8C", "#E9D9BB", "#A58F6D", "#A2521F"),
        Theme("Mint",            "#F1FAF5", "#1E3B30", "#B4E6CC", "#E4F4EB", "#8DB3A1", "#15915F"),
        Theme("Rose",            "#FFF5F6", "#4A2832", "#FFCBD5", "#FDE9EC", "#CBA0AA", "#D83A65"),
        Theme("Solarized Light", "#FDF6E3", "#586E75", "#D9D2BC", "#EEE8D5", "#93A1A1", "#268BD2"),
        Theme("Ink",             "#182040", "#F4EDDF", "#3A4B85", "#202A52", "#66739F", "#FFA64D"),
        Theme("Graphite",        "#1E1F22", "#DADCE0", "#3D4654", "#27292D", "#686C74", "#5BA8FF"),
        Theme("Nord",            "#2E3440", "#D8DEE9", "#4C5B73", "#363D4B", "#6D7A91", "#88C0D0"),
        Theme("Dracula",         "#282A36", "#F8F8F2", "#4F5372", "#323543", "#707AA5", "#FF79C6"),
        Theme("Solarized Dark",  "#002B36", "#A3B1B1", "#174D59", "#073642", "#587078", "#B58900"),
        Theme("Terminal",        "#0A0F0A", "#5CF08A", "#1E5230", "#101A11", "#397A4B", "#A8FF60"),
    ]
}

extension NSColor {
    convenience init?(hex: String) {
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard s.count == 6, s.allSatisfy(\.isHexDigit), let v = UInt32(s, radix: 16) else { return nil }
        self.init(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255,
                  blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    static func theme(_ hex: String) -> NSColor { NSColor(hex: hex) ?? .textColor }

    var hexString: String {
        guard let c = usingColorSpace(.sRGB) else { return "#000000" }
        func b(_ f: CGFloat) -> Int { Int((min(max(f, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", b(c.redComponent), b(c.greenComponent), b(c.blueComponent))
    }
    var isDark: Bool {
        guard let c = usingColorSpace(.sRGB) else { return false }
        return 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent < 0.5
    }
}
