import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    var body: some View {
        TabView {
            ThemeSettings().tabItem { Label("Themes", systemImage: "paintpalette") }
            EditorSettings().tabItem { Label("Editor", systemImage: "textformat") }
        }
        .padding(16)
        .frame(width: 660, height: 680)
    }
}

private struct ThemeSettings: View {
    @ObservedObject private var prefs = Preferences.shared
    private let columns = [GridItem(.adaptive(minimum: 136), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Match macOS light and dark mode", isOn: $prefs.matchSystem)
            if prefs.matchSystem {
                HStack {
                    picker("In light mode", $prefs.lightThemeID)
                    picker("In dark mode", $prefs.darkThemeID)
                }
            }
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(prefs.allThemes) { t in
                        Button { prefs.select(t.id) } label: { ThemeCard(theme: t, selected: t.id == prefs.theme.id) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(t.name)
                    }
                }
                .padding(4)
            }
            Divider()
            if prefs.isCustom(prefs.theme) { editor } else {
                Text("\(prefs.theme.name) is built in. Duplicate it to change its colors.").foregroundStyle(.secondary)
            }
            HStack {
                Button("Duplicate \(prefs.theme.name)") { prefs.addCustom(prefs.theme, name: prefs.theme.name + " Copy") }
                Spacer()
                Button("Import…", action: importTheme)
                Button("Export…", action: exportTheme)
            }
        }
        .padding(12)
    }

    private func picker(_ title: String, _ binding: Binding<String>) -> some View {
        Picker(title, selection: binding) { ForEach(prefs.allThemes) { Text($0.name).tag($0.id) } }
    }

    private var editor: some View {
        let theme = prefs.theme
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Theme name", text: Binding(get: { theme.name }, set: { var t = theme; t.name = $0; prefs.update(t) }))
                Button("Delete", role: .destructive) { prefs.delete(theme) }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), spacing: 8) {
                well("Background", \.background); well("Text", \.text); well("Accent", \.accent)
                well("Selection", \.selection); well("Current line", \.currentLine); well("Line numbers", \.lineNumber)
            }
        }
    }

    private func well(_ title: String, _ key: WritableKeyPath<Theme, String>) -> some View {
        let theme = prefs.theme
        return ColorPicker(title, selection: Binding(
            get: { Color(nsColor: .theme(theme[keyPath: key])) },
            set: { var t = theme; t[keyPath: key] = NSColor($0).hexString; prefs.update(t) }
        ), supportsOpacity: false)
    }

    private func exportTheme() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = prefs.theme.name + ".json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do { try encoder.encode(prefs.theme).write(to: url) } catch { NSApp.presentError(error) }
    }

    private func importTheme() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let data = try? Data(contentsOf: url), let t = try? JSONDecoder().decode(Theme.self, from: data), t.isValid {
            prefs.addCustom(t, name: t.name)
        } else {
            let alert = NSAlert()
            alert.messageText = "That file isn’t a noteEdit theme"
            alert.informativeText = "Choose a JSON file exported from noteEdit, with colors written like #1A2B3C."
            alert.runModal()
        }
    }
}

private struct ThemeCard: View {
    let theme: Theme
    let selected: Bool
    private func c(_ hex: String) -> Color { Color(nsColor: .theme(hex)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
                bar(theme.text, 74)
                HStack(spacing: 2) { bar(theme.text, 48); c(theme.accent).frame(width: 2, height: 13) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
                    .background(c(theme.currentLine))
                bar(theme.text, 62).padding(3).background(c(theme.selection))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(c(theme.background))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.15), lineWidth: selected ? 3 : 1))
            Text(theme.name).font(.callout).fontWeight(selected ? .semibold : .regular).lineLimit(1)
        }
        .contentShape(Rectangle())
    }
    private func bar(_ hex: String, _ width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 2).fill(c(hex)).frame(width: width, height: 5)
    }
}

private struct EditorSettings: View {
    @ObservedObject private var prefs = Preferences.shared
    private let families = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }

    var body: some View {
        Form {
            Picker("Font", selection: $prefs.fontFamily) {
                Text("System Mono").tag("")
                Divider()
                ForEach(families, id: \.self) { Text($0).tag($0) }
            }
            Stepper("Size: \(Int(prefs.fontSize)) pt", value: $prefs.fontSize, in: 8...72)
            Picker("Line spacing", selection: $prefs.lineSpacing) {
                Text("Tight").tag(0.0); Text("Normal").tag(0.3); Text("Roomy").tag(0.6)
            }
            Picker("Tab width", selection: $prefs.tabWidth) { ForEach([2, 4, 8], id: \.self) { Text("\($0) spaces").tag($0) } }
            Toggle("Wrap long lines", isOn: $prefs.wordWrap)
            Toggle("Line numbers", isOn: $prefs.lineNumbers)
            Toggle("Highlight current line", isOn: $prefs.highlightLine)
            Toggle("Status bar", isOn: $prefs.statusBar)
            Toggle("Check spelling while typing", isOn: $prefs.spellCheck)
        }
        .formStyle(.grouped)
    }
}
