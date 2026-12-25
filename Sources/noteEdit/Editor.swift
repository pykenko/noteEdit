import AppKit

final class EditorTextView: NSTextView {
    var currentLineColor: NSColor?

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let color = currentLineColor, selectedRange().length == 0,
              let lm = layoutManager, let tc = textContainer else { return }
        let ns = string as NSString
        let caret = selectedRange().location
        var line: NSRect
        if caret == ns.length, ns.length == 0 || lm.extraLineFragmentTextContainer != nil {
            line = lm.extraLineFragmentRect
        } else {
            let para = ns.lineRange(for: NSRange(location: caret, length: 0))
            line = lm.boundingRect(forGlyphRange: lm.glyphRange(forCharacterRange: para, actualCharacterRange: nil), in: tc)
        }
        line.origin.x = 0
        line.origin.y += textContainerOrigin.y
        line.size.width = bounds.width
        color.setFill()
        line.intersection(rect).fill()
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        needsDisplay = true
    }

    /// New lines keep the indentation of the line above.
    override func insertNewline(_ sender: Any?) {
        let ns = string as NSString
        let caret = selectedRange().location
        let start = ns.lineRange(for: NSRange(location: caret, length: 0)).location
        let before = ns.substring(with: NSRange(location: start, length: caret - start))
        let indent = String(before.prefix { $0 == " " || $0 == "\t" })
        insertText("\n" + indent, replacementRange: selectedRange())
    }
}

/// Line numbers, drawn beside the scroll view.
final class GutterView: NSView {
    weak var textView: NSTextView?
    var lineStarts: [Int] = [0]
    var background = NSColor.textBackgroundColor
    var color = NSColor.secondaryLabelColor
    var activeColor = NSColor.textColor
    override var isFlipped: Bool { true }

    private var font: NSFont {
        .monospacedDigitSystemFont(ofSize: max(9, CGFloat(Preferences.shared.fontSize) * 0.8), weight: .regular)
    }
    var idealWidth: CGFloat {
        let digits = max(3, String(lineStarts.count).count)
        return ceil(("8" as NSString).size(withAttributes: [.font: font]).width * CGFloat(digits)) + 24
    }

    /// Zero-based line containing a character offset.
    func line(at location: Int) -> Int {
        var lo = 0, hi = lineStarts.count
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            if lineStarts[mid] <= location { lo = mid } else { hi = mid }
        }
        return lo
    }

    override func draw(_ dirtyRect: NSRect) {
        background.setFill()
        bounds.fill()
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer,
              let scroll = tv.enclosingScrollView else { return }
        // Keep numbers out from beside the find bar.
        if scroll.isFindBarVisible, let bar = scroll.findBarView {
            let top = convert(bar.bounds, from: bar).maxY
            NSBezierPath(rect: NSRect(x: 0, y: top, width: bounds.width, height: max(0, bounds.height - top))).addClip()
        }

        let length = (tv.string as NSString).length
        let origin = tv.textContainerOrigin
        let visible = tv.visibleRect.offsetBy(dx: -origin.x, dy: -origin.y)
        let glyphs = lm.glyphRange(forBoundingRect: visible, in: tc)
        let chars = lm.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        let active = line(at: tv.selectedRange().location)

        for i in line(at: chars.location)..<lineStarts.count {
            let start = lineStarts[i]
            if start > NSMaxRange(chars) { break }
            let rect: NSRect
            if start < length {
                rect = lm.lineFragmentUsedRect(forGlyphAt: lm.glyphIndexForCharacter(at: start), effectiveRange: nil)
            } else {
                rect = lm.extraLineFragmentUsedRect
            }
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: i == active ? activeColor : color]
            let label = "\(i + 1)" as NSString
            let size = label.size(withAttributes: attrs)
            let y = convert(NSPoint(x: 0, y: rect.minY + origin.y), from: tv).y
            let textHeight = lm.defaultLineHeight(for: Preferences.shared.font)
            label.draw(at: NSPoint(x: bounds.width - 12 - size.width, y: y + (textHeight - size.height) / 2), withAttributes: attrs)
        }
    }
}

final class EditorViewController: NSViewController, NSTextViewDelegate, NSMenuItemValidation {
    private(set) var textView: EditorTextView!
    private weak var document: Document?
    private let scroll = NSScrollView()
    private let gutter = GutterView()
    private let status = NSView()
    private let position = NSTextField(labelWithString: "")
    private let counts = NSTextField(labelWithString: "")
    private var gutterWidth: NSLayoutConstraint!
    private var statusHeight: NSLayoutConstraint!
    private var countTimer: Timer?
    private var countGeneration = 0

    init(document: Document) {
        self.document = document
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { countTimer?.invalidate() }

    override func loadView() {
        // Built by hand so the view uses TextKit 1, whose layout manager drives the line numbers.
        let storage = NSTextStorage(), lm = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        storage.addLayoutManager(lm)
        lm.addTextContainer(container)
        lm.allowsNonContiguousLayout = true
        let tv = EditorTextView(frame: NSRect(x: 0, y: 0, width: 700, height: 500), textContainer: container)
        textView = tv
        tv.delegate = self
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.usesFindBar = true
        tv.isIncrementalSearchingEnabled = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isAutomaticLinkDetectionEnabled = false
        tv.isAutomaticDataDetectionEnabled = false
        tv.smartInsertDeleteEnabled = false
        tv.usesFontPanel = false
        tv.textContainerInset = NSSize(width: 6, height: 12)
        tv.minSize = .zero
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        tv.isVerticallyResizable = true

        scroll.documentView = tv
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.contentView.postsBoundsChangedNotifications = true
        gutter.textView = tv
        gutter.clipsToBounds = true
        status.wantsLayer = true
        status.clipsToBounds = true
        for l in [position, counts] {
            l.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            l.lineBreakMode = .byTruncatingTail
            l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            l.translatesAutoresizingMaskIntoConstraints = false
            status.addSubview(l)
        }
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 820, height: 620))
        for v in [gutter, scroll, status] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(v)
        }
        gutterWidth = gutter.widthAnchor.constraint(equalToConstant: 40)
        statusHeight = status.heightAnchor.constraint(equalToConstant: 26)
        NSLayoutConstraint.activate([
            gutterWidth, statusHeight,
            gutter.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            gutter.topAnchor.constraint(equalTo: root.safeAreaLayoutGuide.topAnchor),
            gutter.bottomAnchor.constraint(equalTo: status.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: gutter.trailingAnchor),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: gutter.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: status.topAnchor),
            status.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            status.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            status.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            position.leadingAnchor.constraint(equalTo: status.leadingAnchor, constant: 14),
            position.centerYAnchor.constraint(equalTo: status.centerYAnchor),
            counts.trailingAnchor.constraint(equalTo: status.trailingAnchor, constant: -14),
            counts.centerYAnchor.constraint(equalTo: status.centerYAnchor),
            counts.leadingAnchor.constraint(greaterThanOrEqualTo: position.trailingAnchor, constant: 12),
        ])
        view = root

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        nc.addObserver(self, selector: #selector(applyPreferences), name: .preferencesChanged, object: nil)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        applyPreferences()
    }

    @objc private func scrolled() { gutter.needsDisplay = true }

    func load(_ text: String) {
        _ = view
        textView.string = text
        textView.undoManager?.removeAllActions()
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        applyPreferences()
        textChanged()
    }

    // MARK: Appearance

    @objc func applyPreferences() {
        let p = Preferences.shared, t = p.theme
        let bg = NSColor.theme(t.background), fg = NSColor.theme(t.text)

        let style = NSMutableParagraphStyle()
        style.lineSpacing = CGFloat(p.fontSize * p.lineSpacing)
        style.tabStops = []
        style.defaultTabInterval = (" " as NSString).size(withAttributes: [.font: p.font]).width * CGFloat(p.tabWidth)
        let attrs: [NSAttributedString.Key: Any] = [.font: p.font, .foregroundColor: fg, .paragraphStyle: style]
        textView.defaultParagraphStyle = style
        textView.typingAttributes = attrs
        if let s = textView.textStorage, s.length > 0 { s.setAttributes(attrs, range: NSRange(location: 0, length: s.length)) }

        textView.backgroundColor = bg
        textView.insertionPointColor = .theme(t.accent)
        textView.selectedTextAttributes = [.backgroundColor: NSColor.theme(t.selection)]
        textView.currentLineColor = p.highlightLine ? .theme(t.currentLine) : nil
        textView.isContinuousSpellCheckingEnabled = p.spellCheck
        scroll.backgroundColor = bg

        // Word wrap
        textView.isHorizontallyResizable = !p.wordWrap
        textView.textContainer?.widthTracksTextView = p.wordWrap
        scroll.hasHorizontalScroller = !p.wordWrap
        if p.wordWrap {
            textView.autoresizingMask = [.width]
            textView.setFrameSize(NSSize(width: scroll.contentSize.width, height: textView.frame.height))
            textView.textContainer?.size = NSSize(width: scroll.contentSize.width - 12, height: .greatestFiniteMagnitude)
        } else {
            textView.autoresizingMask = []
            textView.minSize = scroll.contentSize
            textView.textContainer?.size = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        }

        gutter.background = bg
        gutter.color = .theme(t.lineNumber)
        gutter.activeColor = .theme(t.accent)
        gutter.isHidden = !p.lineNumbers
        gutterWidth.constant = p.lineNumbers ? gutter.idealWidth : 8
        status.isHidden = !p.statusBar
        statusHeight.constant = p.statusBar ? 26 : 0
        status.layer?.backgroundColor = NSColor.theme(t.currentLine).cgColor
        let statusColor = fg.blended(withFraction: 0.3, of: bg) ?? fg
        position.textColor = statusColor
        counts.textColor = statusColor

        if let w = view.window {
            w.appearance = NSAppearance(named: t.isDark ? .darkAqua : .aqua)
            w.backgroundColor = bg
        }
        gutter.needsDisplay = true
        textView.needsDisplay = true
    }

    // MARK: Text changes

    func textDidChange(_ notification: Notification) { textChanged() }

    func textViewDidChangeSelection(_ notification: Notification) {
        gutter.needsDisplay = true
        updateStatus()
    }

    private func textChanged() {
        let ns = textView.string as NSString
        var starts = [0], i = 0
        while i < ns.length {
            var end = 0, contentsEnd = 0
            ns.getLineStart(nil, end: &end, contentsEnd: &contentsEnd, for: NSRange(location: i, length: 0))
            if end > contentsEnd { starts.append(end) }
            i = end
        }
        gutter.lineStarts = starts
        if Preferences.shared.lineNumbers { gutterWidth.constant = gutter.idealWidth }
        gutter.needsDisplay = true
        updateStatus()
        countTimer?.invalidate()
        countTimer = .scheduledTimer(withTimeInterval: 0.25, repeats: false) { [weak self] _ in self?.updateCounts() }
    }

    func updateStatus() {
        let sel = textView.selectedRange()
        let line = gutter.line(at: sel.location)
        var s = "Ln \(line + 1), Col \(sel.location - gutter.lineStarts[line] + 1)"
        if sel.length > 0 { s += "  (\(sel.length) selected)" }
        position.stringValue = s
    }

    private func updateCounts() {
        // Counted off the main thread so big files stay responsive.
        let text = String(decoding: textView.string.utf16, as: UTF16.self)
        countGeneration += 1
        let generation = countGeneration
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var words = 0, inWord = false
            for scalar in text.unicodeScalars {
                let space = scalar.properties.isWhitespace
                if !space && !inWord { words += 1 }
                inWord = !space
            }
            let characters = text.count
            DispatchQueue.main.async {
                guard let self, self.countGeneration == generation else { return }
                let file = self.document?.file ?? TextFile()
                self.counts.stringValue = "\(words) words   \(characters) characters   \(file.encodingName)   \(file.usesCRLF ? "CRLF" : "LF")"
            }
        }
    }

    // MARK: Go to line

    @objc func goToLine(_ sender: Any?) {
        guard let window = view.window else { return }
        let total = gutter.lineStarts.count
        let alert = NSAlert()
        alert.messageText = "Go to Line"
        alert.informativeText = "Enter a line from 1 to \(total)."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        alert.accessoryView = field
        alert.addButton(withTitle: "Go")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self,
                  let n = Int(field.stringValue.trimmingCharacters(in: .whitespaces)) else { return }
            let starts = self.gutter.lineStarts
            let range = NSRange(location: starts[min(max(n, 1), starts.count) - 1], length: 0)
            self.textView.setSelectedRange(range)
            self.textView.scrollRangeToVisible(range)
            window.makeFirstResponder(self.textView)
        }
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool { true }
}
