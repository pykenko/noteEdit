import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    private var settingsWindow: NSWindow?
    private let recentMenu = NSMenu(title: "Open Recent")
    private let themeMenu = NSMenu(title: "Theme")
    private var prefs: Preferences { .shared }

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Start on a blank page, never on an Open dialog.
        UserDefaults.standard.register(defaults: ["NSShowAppCentricOpenPanelInsteadOfUntitledFile": false])
        buildMenu()
    }
    func applicationDidFinishLaunching(_ notification: Notification) { NSApp.activate(ignoringOtherApps: true) }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    // MARK: Actions

    @objc func showSettings(_ sender: Any?) {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            w.title = "noteEdit Settings"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.isRestorable = false
            w.tabbingMode = .disallowed
            w.center()
            settingsWindow = w
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    @objc func newTab(_ sender: Any?) {
        if let c = NSApp.mainWindow?.windowController as? EditorWindowController { c.newWindowForTab(sender) }
        else { NSDocumentController.shared.newDocument(sender) }
    }
    @objc func openRecent(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error { NSApp.presentError(error) }
        }
    }
    @objc func pickTheme(_ sender: NSMenuItem) { if let id = sender.representedObject as? String { prefs.select(id) } }
    @objc func nextTheme(_ sender: Any?) { prefs.cycleTheme() }
    @objc func toggleMatchSystem(_ sender: Any?) { prefs.matchSystem.toggle() }
    @objc func zoomIn(_ sender: Any?) { prefs.zoom(1) }
    @objc func zoomOut(_ sender: Any?) { prefs.zoom(-1) }
    @objc func zoomReset(_ sender: Any?) { prefs.fontSize = Preferences.defaultFontSize }
    @objc func toggleWrap(_ sender: Any?) { prefs.wordWrap.toggle() }
    @objc func toggleNumbers(_ sender: Any?) { prefs.lineNumbers.toggle() }
    @objc func toggleStatus(_ sender: Any?) { prefs.statusBar.toggle() }
    @objc func toggleSpelling(_ sender: Any?) { prefs.spellCheck.toggle() }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        func check(_ on: Bool) { item.state = on ? .on : .off }
        switch item.action {
        case #selector(toggleWrap): check(prefs.wordWrap)
        case #selector(toggleNumbers): check(prefs.lineNumbers)
        case #selector(toggleStatus): check(prefs.statusBar)
        case #selector(toggleSpelling): check(prefs.spellCheck)
        default: break
        }
        return true
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if menu === recentMenu {
            for url in NSDocumentController.shared.recentDocumentURLs {
                let i = add(menu, url.lastPathComponent, #selector(openRecent), target: self)
                i.representedObject = url
                i.toolTip = url.path
            }
            if menu.items.isEmpty { menu.addItem(withTitle: "No Recent Files", action: nil, keyEquivalent: "") }
            menu.addItem(.separator())
            add(menu, "Clear Menu", #selector(NSDocumentController.clearRecentDocuments(_:)))
        } else {
            add(menu, "Match macOS Light/Dark", #selector(toggleMatchSystem), target: self).state = prefs.matchSystem ? .on : .off
            menu.addItem(.separator())
            for t in prefs.allThemes {
                let i = add(menu, t.name, #selector(pickTheme), target: self)
                i.representedObject = t.id
                i.state = t.id == prefs.theme.id ? .on : .off
            }
            menu.addItem(.separator())
            add(menu, "Customize Themes…", #selector(showSettings), target: self)
        }
    }

    // MARK: Menu bar

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector?, _ key: String = "",
                     _ mods: NSEvent.ModifierFlags = .command, target: AnyObject? = nil, tag: Int = 0) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        if !key.isEmpty { i.keyEquivalentModifierMask = mods }
        i.target = target
        i.tag = tag
        menu.addItem(i)
        return i
    }

    private func buildMenu() {
        let bar = NSMenu()
        func menu(_ title: String, _ build: (NSMenu) -> Void) {
            let item = NSMenuItem(), m = NSMenu(title: title)
            build(m)
            item.submenu = m
            bar.addItem(item)
        }
        menu("noteEdit") { m in
            add(m, "About noteEdit", #selector(NSApplication.orderFrontStandardAboutPanel(_:)))
            m.addItem(.separator())
            add(m, "Settings…", #selector(showSettings), ",", target: self)
            m.addItem(.separator())
            add(m, "Hide noteEdit", #selector(NSApplication.hide(_:)), "h")
            add(m, "Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option])
            add(m, "Show All", #selector(NSApplication.unhideAllApplications(_:)))
            m.addItem(.separator())
            add(m, "Quit noteEdit", #selector(NSApplication.terminate(_:)), "q")
        }
        menu("File") { m in
            add(m, "New", #selector(NSDocumentController.newDocument(_:)), "n")
            add(m, "New Tab", #selector(newTab), "t", target: self)
            add(m, "Open…", #selector(NSDocumentController.openDocument(_:)), "o")
            recentMenu.delegate = self
            add(m, "Open Recent", nil).submenu = recentMenu
            m.addItem(.separator())
            add(m, "Close", #selector(NSWindow.performClose(_:)), "w")
            add(m, "Save", #selector(NSDocument.save(_:)), "s")
            add(m, "Save As…", #selector(NSDocument.saveAs(_:)), "s", [.command, .shift])
            add(m, "Rename…", #selector(NSDocument.rename(_:)))
            add(m, "Revert to Saved", #selector(NSDocument.revertToSaved(_:)))
            m.addItem(.separator())
            add(m, "Print…", #selector(NSDocument.printDocument(_:)), "p")
        }
        menu("Edit") { m in
            add(m, "Undo", Selector(("undo:")), "z")
            add(m, "Redo", Selector(("redo:")), "z", [.command, .shift])
            m.addItem(.separator())
            add(m, "Cut", #selector(NSText.cut(_:)), "x")
            add(m, "Copy", #selector(NSText.copy(_:)), "c")
            add(m, "Paste", #selector(NSText.paste(_:)), "v")
            add(m, "Select All", #selector(NSText.selectAll(_:)), "a")
            m.addItem(.separator())
            let find = #selector(NSResponder.performTextFinderAction(_:))
            add(m, "Find…", find, "f", tag: NSTextFinder.Action.showFindInterface.rawValue)
            add(m, "Find and Replace…", find, "f", [.command, .option], tag: NSTextFinder.Action.showReplaceInterface.rawValue)
            add(m, "Find Next", find, "g", tag: NSTextFinder.Action.nextMatch.rawValue)
            add(m, "Find Previous", find, "g", [.command, .shift], tag: NSTextFinder.Action.previousMatch.rawValue)
            add(m, "Go to Line…", #selector(EditorViewController.goToLine(_:)), "l")
            m.addItem(.separator())
            add(m, "Check Spelling While Typing", #selector(toggleSpelling), target: self)
        }
        menu("View") { m in
            themeMenu.delegate = self
            add(m, "Theme", nil).submenu = themeMenu
            add(m, "Next Theme", #selector(nextTheme), "t", [.command, .option], target: self)
            m.addItem(.separator())
            add(m, "Zoom In", #selector(zoomIn), "+", target: self)
            // Lets ⌘= work without holding Shift.
            let alt = add(m, "Zoom In", #selector(zoomIn), "=", target: self)
            alt.isHidden = true
            alt.allowsKeyEquivalentWhenHidden = true
            add(m, "Zoom Out", #selector(zoomOut), "-", target: self)
            add(m, "Actual Size", #selector(zoomReset), "0", target: self)
            m.addItem(.separator())
            add(m, "Wrap Lines", #selector(toggleWrap), target: self)
            add(m, "Line Numbers", #selector(toggleNumbers), target: self)
            add(m, "Status Bar", #selector(toggleStatus), target: self)
        }
        menu("Window") { m in
            add(m, "Minimize", #selector(NSWindow.performMiniaturize(_:)), "m")
            add(m, "Zoom", #selector(NSWindow.performZoom(_:)))
            NSApp.windowsMenu = m
        }
        NSApp.mainMenu = bar
    }
}
