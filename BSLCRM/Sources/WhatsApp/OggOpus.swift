import Foundation

/// Monta um arquivo OGG/Opus (o formato das mensagens de voz do WhatsApp) a partir de pacotes Opus.
/// Formato: RFC 7845 (Opus em Ogg) sobre RFC 3533 (páginas Ogg).
struct OggOpusWriter {
    private(set) var output = Data()
    private let serial: UInt32
    private let preSkip: UInt16
    private var sequence: UInt32 = 0
    private var samples: Int64 = 0
    private var pending: [Data] = []
    private var pendingSegments = 0
    private var pendingBytes = 0

    /// - Parameters:
    ///   - preSkip: amostras (a 48 kHz) que o tocador descarta no início (atraso do codificador).
    ///   - inputSampleRate: taxa do áudio original (só informativo).
    init(channels: UInt8 = 1, preSkip: UInt16 = 312, inputSampleRate: UInt32 = 48_000,
         serial: UInt32 = UInt32.random(in: 1...UInt32.max)) {
        self.serial = serial
        self.preSkip = preSkip

        var head = Data("OpusHead".utf8)
        head.append(1)                                  // versão
        head.append(channels)
        head.appendLittleEndian(preSkip)
        head.appendLittleEndian(inputSampleRate)
        head.appendLittleEndian(UInt16(0))              // ganho de saída
        head.append(0)                                  // mapeamento de canais 0 (mono/estéreo)
        writePage(packets: [head], granule: 0, flags: 0x02)

        var tags = Data("OpusTags".utf8)
        let vendor = Data("BSL CRM".utf8)
        tags.appendLittleEndian(UInt32(vendor.count))
        tags.append(vendor)
        tags.appendLittleEndian(UInt32(0))              // nenhum comentário
        writePage(packets: [tags], granule: 0, flags: 0)
    }

    /// Acrescenta um pacote Opus que decodifica `sampleCount` amostras a 48 kHz (960 = 20 ms).
    mutating func add(packet: Data, sampleCount: Int) {
        let segments = packet.count / 255 + 1
        if !pending.isEmpty, pendingSegments + segments > 255 || pendingBytes + packet.count > 8_000 {
            // Posição da página = amostras de todos os pacotes até aqui (o pre-skip já está dentro delas).
            flush(flags: 0, granule: samples)
        }
        pending.append(packet)
        pendingSegments += segments
        pendingBytes += packet.count
        samples += Int64(sampleCount)
    }

    /// Fecha o arquivo. `totalSamples` é a duração real a 48 kHz (corta o enchimento do último pacote).
    mutating func finish(totalSamples: Int64? = nil) -> Data {
        var end = samples
        if let totalSamples, totalSamples > 0 { end = min(end, Int64(preSkip) + totalSamples) }
        flush(flags: 0x04, granule: end)
        return output
    }

    private mutating func flush(flags: UInt8, granule: Int64) {
        writePage(packets: pending, granule: granule, flags: flags)
        pending.removeAll(keepingCapacity: true)
        pendingSegments = 0
        pendingBytes = 0
    }

    private mutating func writePage(packets: [Data], granule: Int64, flags: UInt8) {
        var lacing: [UInt8] = []
        for packet in packets {
            var left = packet.count
            while left >= 255 { lacing.append(255); left -= 255 }
            lacing.append(UInt8(left))
        }
        var page = Data("OggS".utf8)
        page.append(0)                                  // versão do formato
        page.append(flags)                              // 1 = continua, 2 = início, 4 = fim
        page.appendLittleEndian(UInt64(bitPattern: granule))
        page.appendLittleEndian(serial)
        page.appendLittleEndian(sequence)
        let crcOffset = page.count
        page.appendLittleEndian(UInt32(0))              // CRC, preenchido abaixo
        page.append(UInt8(lacing.count))
        page.append(contentsOf: lacing)
        for packet in packets { page.append(packet) }
        let crc = OggCRC.checksum(page)
        page[crcOffset] = UInt8(crc & 0xFF)
        page[crcOffset + 1] = UInt8((crc >> 8) & 0xFF)
        page[crcOffset + 2] = UInt8((crc >> 16) & 0xFF)
        page[crcOffset + 3] = UInt8((crc >> 24) & 0xFF)
        output.append(page)
        sequence += 1
    }
}

/// Lê informações de um OGG pronto, sem decodificar o áudio.
enum OggOpusInfo {
    /// É OGG com Opus dentro (e não Vorbis, por exemplo)?
    static func isOpus(_ data: Data) -> Bool {
        guard data.count > 64, data.prefix(4) == Data("OggS".utf8) else { return false }
        return data.prefix(80).range(of: Data("OpusHead".utf8)) != nil
    }

    /// Duração em segundos: posição da última página menos o pre-skip, a 48 kHz.
    static func duration(_ data: Data) -> Double? {
        guard isOpus(data), let head = data.prefix(80).range(of: Data("OpusHead".utf8)) else { return nil }
        let preSkipOffset = head.lowerBound + 10
        guard data.count > preSkipOffset + 1 else { return nil }
        let preSkip = Int64(data[preSkipOffset]) | Int64(data[preSkipOffset + 1]) << 8
        let tailStart = max(data.startIndex, data.endIndex - 70_000)
        guard let last = data.range(of: Data("OggS".utf8), options: .backwards, in: tailStart..<data.endIndex) else {
            return nil
        }
        let granuleOffset = last.lowerBound + 6
        guard data.endIndex >= granuleOffset + 8 else { return nil }
        var granule: UInt64 = 0
        for i in 0..<8 { granule |= UInt64(data[granuleOffset + i]) << (8 * UInt64(i)) }
        let value = Int64(bitPattern: granule) - preSkip
        return value > 0 ? Double(value) / 48_000 : nil
    }
}

enum OggCRC {
    private static let table: [UInt32] = (0..<256).map { index in
        var r = UInt32(index) << 24
        for _ in 0..<8 { r = (r & 0x8000_0000) != 0 ? (r << 1) ^ 0x04C1_1DB7 : r << 1 }
        return r
    }

    static func checksum(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0
        data.withUnsafeBytes { raw in
            for byte in raw.bindMemory(to: UInt8.self) {
                crc = (crc << 8) ^ table[Int(((crc >> 24) & 0xFF) ^ UInt32(byte))]
            }
        }
        return crc
    }
}

private extension Data {
    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }
}
