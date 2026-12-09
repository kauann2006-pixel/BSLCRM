import Foundation

/// Leitor do arquivo `.log` de um banco LevelDB, o formato em que o Chrome/Brave
/// guarda o `chrome.storage.local` de uma extensão.
///
/// Formato: blocos de 32 KiB; cada registro físico tem cabeçalho de 7 bytes
/// (CRC32 [4], tamanho [2], tipo [1]). Registros lógicos grandes são divididos em
/// FIRST/MIDDLE/LAST. Cada registro lógico é um "write batch":
/// sequência [8] + quantidade [4] + entradas (tipo, chave, valor).
enum LevelDBLog {
    private static let blockSize = 32_768
    private static let headerSize = 7
    /// Registros maiores que isso são montados num arquivo temporário (mapeado),
    /// para não precisar de uma cópia inteira em memória.
    private static let largeRecordThreshold = 16 * 1024 * 1024

    struct ParseError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Lê o log e devolve o valor mais recente de cada chave pedida.
    /// - Parameters:
    ///   - fileURL: arquivo `.log` do LevelDB.
    ///   - wanted: chaves de interesse (nil = todas).
    ///   - temporaryDirectory: onde montar registros grandes.
    static func readLatestValues(fileURL: URL, wanted: Set<String>?, temporaryDirectory: URL) throws -> [String: Data] {
        let file = try Data(contentsOf: fileURL, options: .alwaysMapped)
        var result: [String: Data] = [:]
        var fragments: [Range<Int>] = []
        var position = 0
        var temporaryFiles: [URL] = []

        func handle(record: Data) throws {
            try parseBatch(record) { key, value in
                guard let keyString = String(data: key, encoding: .utf8) else { return }
                if let wanted, !wanted.contains(keyString) { return }
                if let value { result[keyString] = value } else { result.removeValue(forKey: keyString) }
            }
        }

        func assemble(_ ranges: [Range<Int>]) throws -> Data {
            let total = ranges.reduce(0) { $0 + $1.count }
            if total <= largeRecordThreshold {
                var joined = Data(capacity: total)
                for range in ranges { joined.append(file[range]) }
                return joined
            }
            let url = temporaryDirectory.appendingPathComponent("leveldb-\(UUID().uuidString).bin")
            FileManager.default.createFile(atPath: url.path, contents: nil)
            let handle = try FileHandle(forWritingTo: url)
            for range in ranges { handle.write(file[range]) }
            try handle.close()
            temporaryFiles.append(url)
            return try Data(contentsOf: url, options: .alwaysMapped)
        }

        while position + headerSize <= file.count {
            let leftInBlock = blockSize - (position % blockSize)
            if leftInBlock < headerSize { position += leftInBlock; continue }
            let length = Int(file[position + 4]) | (Int(file[position + 5]) << 8)
            let type = file[position + 6]
            position += headerSize
            if type == 0 && length == 0 {
                // Preenchimento até o fim do bloco.
                position += (blockSize - (position % blockSize)) % blockSize
                continue
            }
            guard position + length <= file.count else { break } // registro truncado no fim
            let range = position..<(position + length)
            position += length
            switch type {
            case 1: // FULL
                try handle(record: file.subdata(in: range))
            case 2: // FIRST
                fragments = [range]
            case 3: // MIDDLE
                if !fragments.isEmpty { fragments.append(range) }
            case 4: // LAST
                if !fragments.isEmpty {
                    fragments.append(range)
                    try handle(record: try assemble(fragments))
                    fragments = []
                }
            default:
                fragments = []
            }
        }
        // Os arquivos temporários continuam mapeados pelos valores devolvidos;
        // o sistema apaga a pasta temporária depois. Mantemos a lista só para limpeza explícita.
        _ = temporaryFiles
        return result
    }

    /// Percorre as entradas de um write batch.
    static func parseBatch(_ record: Data, _ body: (Data, Data?) throws -> Void) throws {
        guard record.count >= 12 else { return }
        var index = record.startIndex
        index += 8 // sequência
        let count = Int(record[index]) | Int(record[index + 1]) << 8 | Int(record[index + 2]) << 16 | Int(record[index + 3]) << 24
        index += 4
        for _ in 0..<count {
            guard index < record.endIndex else { throw ParseError(message: "Lote LevelDB incompleto.") }
            let type = record[index]
            index += 1
            let keyLength = try readVarint(record, &index)
            guard index + keyLength <= record.endIndex else { throw ParseError(message: "Chave LevelDB inválida.") }
            let key = record[index..<(index + keyLength)]
            index += keyLength
            if type == 1 {
                let valueLength = try readVarint(record, &index)
                guard index + valueLength <= record.endIndex else { throw ParseError(message: "Valor LevelDB inválido.") }
                let value = record[index..<(index + valueLength)]
                index += valueLength
                try body(Data(key), value)
            } else {
                try body(Data(key), nil)
            }
        }
    }

    private static func readVarint(_ data: Data, _ index: inout Int) throws -> Int {
        var result = 0
        var shift = 0
        while index < data.endIndex {
            let byte = data[index]
            index += 1
            result |= Int(byte & 0x7f) << shift
            if byte < 0x80 { return result }
            shift += 7
            if shift > 63 { break }
        }
        throw ParseError(message: "Número LevelDB inválido.")
    }
}
