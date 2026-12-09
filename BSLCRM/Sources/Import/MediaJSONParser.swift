import Foundation

/// Parser de JSON que lê direto dos bytes e, ao encontrar um texto grande no
/// formato `data:<mime>;base64,...`, grava o arquivo em disco e devolve só o
/// nome dele. Assim, centenas de MB de áudios e vídeos em base64 não viram
/// strings na memória.
///
/// Resultado: `[String: Any]`, `[Any]`, `String`, `Double`, `Int`, `Bool` ou `NSNull`.
final class MediaJSONParser {
    struct ParseError: LocalizedError {
        let message: String
        let offset: Int
        var errorDescription: String? { "JSON inválido (posição \(offset)): \(message)" }
    }

    /// Chamado para cada mídia encontrada; deve devolver o texto que fica no lugar.
    typealias MediaHandler = (_ mime: String, _ bytes: Data) throws -> String

    private let data: Data
    private let onMedia: MediaHandler?
    private let mediaThreshold: Int

    init(data: Data, mediaThreshold: Int = 2048, onMedia: MediaHandler? = nil) {
        self.data = data
        self.onMedia = onMedia
        self.mediaThreshold = mediaThreshold
    }

    func parse() throws -> Any {
        try data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Any in
            var cursor = Cursor(bytes: raw, index: 0)
            let value = try parseValue(&cursor, depth: 0)
            cursor.skipWhitespace()
            return value
        }
    }

    // MARK: - Implementação

    private struct Cursor {
        let bytes: UnsafeRawBufferPointer
        var index: Int

        var isAtEnd: Bool { index >= bytes.count }
        var current: UInt8 { bytes[index] }

        mutating func skipWhitespace() {
            while index < bytes.count {
                switch bytes[index] {
                case 0x20, 0x09, 0x0a, 0x0d: index += 1
                default: return
                }
            }
        }
    }

    private func fail(_ message: String, _ cursor: Cursor) -> ParseError {
        ParseError(message: message, offset: cursor.index)
    }

    private func parseValue(_ c: inout Cursor, depth: Int) throws -> Any {
        guard depth < 512 else { throw fail("aninhamento profundo demais", c) }
        c.skipWhitespace()
        guard !c.isAtEnd else { throw fail("fim inesperado", c) }
        switch c.current {
        case UInt8(ascii: "{"): return try parseObject(&c, depth: depth)
        case UInt8(ascii: "["): return try parseArray(&c, depth: depth)
        case UInt8(ascii: "\""): return try parseString(&c, allowMedia: true)
        case UInt8(ascii: "t"): try expect("true", &c); return true
        case UInt8(ascii: "f"): try expect("false", &c); return false
        case UInt8(ascii: "n"): try expect("null", &c); return NSNull()
        default: return try parseNumber(&c)
        }
    }

    private func expect(_ literal: String, _ c: inout Cursor) throws {
        for byte in literal.utf8 {
            guard !c.isAtEnd, c.current == byte else { throw fail("esperava \(literal)", c) }
            c.index += 1
        }
    }

    private func parseObject(_ c: inout Cursor, depth: Int) throws -> [String: Any] {
        c.index += 1
        var object: [String: Any] = [:]
        c.skipWhitespace()
        if !c.isAtEnd, c.current == UInt8(ascii: "}") { c.index += 1; return object }
        while true {
            c.skipWhitespace()
            guard !c.isAtEnd, c.current == UInt8(ascii: "\"") else { throw fail("esperava chave", c) }
            let key = try parseString(&c, allowMedia: false) as! String
            c.skipWhitespace()
            guard !c.isAtEnd, c.current == UInt8(ascii: ":") else { throw fail("esperava ':'", c) }
            c.index += 1
            object[key] = try parseValue(&c, depth: depth + 1)
            c.skipWhitespace()
            guard !c.isAtEnd else { throw fail("objeto incompleto", c) }
            if c.current == UInt8(ascii: ",") { c.index += 1; continue }
            if c.current == UInt8(ascii: "}") { c.index += 1; return object }
            throw fail("esperava ',' ou '}'", c)
        }
    }

    private func parseArray(_ c: inout Cursor, depth: Int) throws -> [Any] {
        c.index += 1
        var array: [Any] = []
        c.skipWhitespace()
        if !c.isAtEnd, c.current == UInt8(ascii: "]") { c.index += 1; return array }
        while true {
            array.append(try parseValue(&c, depth: depth + 1))
            c.skipWhitespace()
            guard !c.isAtEnd else { throw fail("lista incompleta", c) }
            if c.current == UInt8(ascii: ",") { c.index += 1; continue }
            if c.current == UInt8(ascii: "]") { c.index += 1; return array }
            throw fail("esperava ',' ou ']'", c)
        }
    }

    private func parseString(_ c: inout Cursor, allowMedia: Bool) throws -> Any {
        c.index += 1 // aspas de abertura
        let start = c.index
        var hasEscape = false
        while true {
            guard c.index < c.bytes.count else { throw fail("texto sem fim", c) }
            let byte = c.bytes[c.index]
            if byte == UInt8(ascii: "\"") { break }
            if byte == UInt8(ascii: "\\") { hasEscape = true; c.index += 2; continue }
            c.index += 1
        }
        let end = c.index
        c.index += 1 // aspas de fechamento
        let slice = UnsafeRawBufferPointer(rebasing: c.bytes[start..<end])

        if allowMedia, !hasEscape, let onMedia, slice.count >= mediaThreshold, startsWith(slice, "data:") {
            if let comma = slice.firstIndex(of: UInt8(ascii: ",")), comma < 200 {
                let header = String(decoding: UnsafeRawBufferPointer(rebasing: slice[5..<comma]), as: UTF8.self)
                if header.hasSuffix(";base64") {
                    let mime = header.split(separator: ";").first.map(String.init) ?? "application/octet-stream"
                    let payload = Data(UnsafeRawBufferPointer(rebasing: slice[(comma + 1)...]))
                    if let decoded = Data(base64Encoded: payload, options: .ignoreUnknownCharacters) {
                        return try onMedia(mime, decoded)
                    }
                }
            }
        }

        if !hasEscape { return String(decoding: slice, as: UTF8.self) }
        return try unescape(slice, c)
    }

    private func startsWith(_ slice: UnsafeRawBufferPointer, _ prefix: String) -> Bool {
        let p = Array(prefix.utf8)
        guard slice.count >= p.count else { return false }
        for i in 0..<p.count where slice[i] != p[i] { return false }
        return true
    }

    private func unescape(_ s: UnsafeRawBufferPointer, _ c: Cursor) throws -> String {
        var out: [UInt8] = []
        out.reserveCapacity(s.count)
        var i = 0
        func hex4(_ at: Int) throws -> UInt32 {
            guard at + 4 <= s.count else { throw fail("\\u incompleto", c) }
            var v: UInt32 = 0
            for k in 0..<4 {
                let b = s[at + k]
                v <<= 4
                switch b {
                case 48...57: v |= UInt32(b - 48)
                case 65...70: v |= UInt32(b - 55)
                case 97...102: v |= UInt32(b - 87)
                default: throw fail("\\u inválido", c)
                }
            }
            return v
        }
        while i < s.count {
            let b = s[i]
            if b != UInt8(ascii: "\\") { out.append(b); i += 1; continue }
            guard i + 1 < s.count else { break }
            let e = s[i + 1]
            i += 2
            switch e {
            case UInt8(ascii: "n"): out.append(0x0a)
            case UInt8(ascii: "t"): out.append(0x09)
            case UInt8(ascii: "r"): out.append(0x0d)
            case UInt8(ascii: "b"): out.append(0x08)
            case UInt8(ascii: "f"): out.append(0x0c)
            case UInt8(ascii: "u"):
                var scalar = try hex4(i)
                i += 4
                if (0xD800...0xDBFF).contains(scalar), i + 6 <= s.count, s[i] == UInt8(ascii: "\\"), s[i + 1] == UInt8(ascii: "u") {
                    let low = try hex4(i + 2)
                    if (0xDC00...0xDFFF).contains(low) {
                        scalar = 0x10000 + ((scalar - 0xD800) << 10) + (low - 0xDC00)
                        i += 6
                    }
                }
                let u = Unicode.Scalar(scalar) ?? "\u{FFFD}"
                out.append(contentsOf: Array(String(Character(u)).utf8))
            default: out.append(e) // \" \\ \/
            }
        }
        return String(decoding: out, as: UTF8.self)
    }

    private func parseNumber(_ c: inout Cursor) throws -> Any {
        let start = c.index
        var isInteger = true
        scan: while c.index < c.bytes.count {
            switch c.bytes[c.index] {
            case UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "-"), UInt8(ascii: "+"):
                c.index += 1
            case UInt8(ascii: "."), UInt8(ascii: "e"), UInt8(ascii: "E"):
                isInteger = false
                c.index += 1
            default:
                break scan
            }
        }
        guard c.index > start else { throw fail("valor inesperado", c) }
        let text = String(decoding: UnsafeRawBufferPointer(rebasing: c.bytes[start..<c.index]), as: UTF8.self)
        if isInteger, let value = Int(text) { return value }
        guard let value = Double(text) else { throw fail("número inválido", c) }
        return value
    }
}
