import AppKit

/// Text decoded from disk, remembering how it was stored so saving doesn't silently change the format.
struct TextFile {
    var text = ""
    var encoding: String.Encoding = .utf8
    var hasUTF8BOM = false
    var usesCRLF = false

    init() {}

    init(data: Data) {
        var body = data
        if data.starts(with: [0xEF, 0xBB, 0xBF]) { hasUTF8BOM = true; body = data.dropFirst(3) }
        if data.starts(with: [0xFF, 0xFE]), let s = String(data: data.dropFirst(2), encoding: .utf16LittleEndian) {
            text = s; encoding = .utf16LittleEndian
        } else if data.starts(with: [0xFE, 0xFF]), let s = String(data: data.dropFirst(2), encoding: .utf16BigEndian) {
            text = s; encoding = .utf16BigEndian
        } else if let s = String(data: body, encoding: .utf8) {
            text = s
        } else {
            hasUTF8BOM = false
            // Latin-1 maps every byte, so any remaining file survives a round trip unchanged.
            text = String(data: data, encoding: .isoLatin1) ?? ""
            encoding = .isoLatin1
        }
        // Only normalise when every line break is CRLF; mixed files are left exactly as they are.
        var crlf = 0, other = 0, previous: UInt16 = 0
        for u in text.utf16 {
            if u == 10 { if previous == 13 { crlf += 1; other -= 1 } else { other += 1 } }
            if u == 13 { other += 1 }
            previous = u
        }
        if crlf > 0 && other == 0 {
            usesCRLF = true
            text = text.replacingOccurrences(of: "\r\n", with: "\n", options: .literal)
        }
    }

    /// Falls back to UTF-8 if the text gained characters the original encoding can't hold.
    mutating func encoded(_ string: String) -> Data {
        var s = string
        if usesCRLF {
            s = s.replacingOccurrences(of: "\r\n", with: "\n", options: .literal)
                .replacingOccurrences(of: "\n", with: "\r\n", options: .literal)
        }
        if encoding != .utf8, let data = s.data(using: encoding, allowLossyConversion: false) {
            switch encoding {
            case .utf16LittleEndian: return Data([0xFF, 0xFE]) + data
            case .utf16BigEndian: return Data([0xFE, 0xFF]) + data
            default: return data
            }
        }
        encoding = .utf8
        return (hasUTF8BOM ? Data([0xEF, 0xBB, 0xBF]) : Data()) + Data(s.utf8)
    }

    var encodingName: String {
        switch encoding {
        case .utf16LittleEndian, .utf16BigEndian: return "UTF-16"
        case .isoLatin1: return "Latin-1"
        default: return hasUTF8BOM ? "UTF-8 BOM" : "UTF-8"
        }
    }
}
