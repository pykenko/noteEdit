import AppKit
import UniformTypeIdentifiers

@objc(Document)
final class Document: NSDocument {
    private(set) var file = TextFile()
    private var importedRichText = false
    private var editor: EditorViewController? { windowControllers.first?.contentViewController as? EditorViewController }

    override class var autosavesInPlace: Bool { true }

    override func makeWindowControllers() {
        if importedRichText {
            // Rich text opens as an untitled plain-text copy, so the original is never overwritten.
            let name = fileURL?.deletingPathExtension().lastPathComponent
            fileURL = nil
            fileType = UTType.plainText.identifier
            if let name { displayName = name }
            updateChangeCount(.changeDone)
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 820, height: 620),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.minSize = NSSize(width: 360, height: 240)
        window.titlebarAppearsTransparent = true
        window.tabbingIdentifier = "noteEdit.editor"
        window.center()
        let controller = EditorWindowController(window: window)
        controller.shouldCascadeWindows = true
        let vc = EditorViewController(document: self)
        controller.contentViewController = vc
        window.setContentSize(NSSize(width: 820, height: 620))
        addWindowController(controller)
        vc.load(file.text)
        window.makeFirstResponder(vc.textView)
    }

    override func read(from data: Data, ofType typeName: String) throws {
        if data.starts(with: Array("{\\rtf".utf8)),
           let rich = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf],
                                              documentAttributes: nil) {
            file = TextFile()
            file.text = rich.string
            importedRichText = true
        } else {
            file = TextFile(data: data)
        }
        editor?.load(file.text) // set when reverting an open document
    }

    override func data(ofType typeName: String) throws -> Data {
        let data = file.encoded(editor?.textView.string ?? file.text)
        editor?.updateStatus()
        return data
    }

    // Let people save with any extension instead of forcing .txt.
    override func prepareSavePanel(_ panel: NSSavePanel) -> Bool {
        panel.allowedContentTypes = []
        panel.allowsOtherFileTypes = true
        panel.isExtensionHidden = false
        if fileURL == nil, !panel.nameFieldStringValue.contains(".") { panel.nameFieldStringValue += ".txt" }
        return true
    }
    override var shouldRunSavePanelWithAccessoryView: Bool { false }

    override func printOperation(withSettings settings: [NSPrintInfo.AttributeKey: Any]) throws -> NSPrintOperation {
        let info = printInfo.copy() as! NSPrintInfo
        info.dictionary().addEntries(from: settings)
        info.isVerticallyCentered = false
        let width = info.paperSize.width - info.leftMargin - info.rightMargin
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: 100))
        view.appearance = NSAppearance(named: .aqua)
        view.string = editor?.textView.string ?? file.text
        view.font = NSFont(descriptor: Preferences.shared.font.fontDescriptor, size: 11)
        view.textColor = .black
        view.sizeToFit()
        return NSPrintOperation(view: view, printInfo: info)
    }
}

final class EditorWindowController: NSWindowController {
    // Implementing this also makes AppKit show the "+" button in the tab bar.
    @objc override func newWindowForTab(_ sender: Any?) {
        guard let doc = try? NSDocumentController.shared.makeUntitledDocument(ofType: UTType.plainText.identifier) else { return }
        NSDocumentController.shared.addDocument(doc)
        doc.makeWindowControllers()
        guard let new = doc.windowControllers.first?.window else { return }
        window?.addTabbedWindow(new, ordered: .above)
        new.makeKeyAndOrderFront(nil)
    }
}
