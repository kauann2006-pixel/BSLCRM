import AVFoundation
import Foundation

/// Prepara um áudio para chegar como mensagem de voz (o "microfone verde"): OGG/Opus mono 48 kHz,
/// o mesmo formato que o WhatsApp grava. É o que o bslbot faz no servidor com o ffmpeg:
/// MP3, M4A e WAV mandados como voz chegam ao cliente como "áudio não disponível" ou falham
/// quando são longos (arquivo grande demais para a mensagem de voz).
enum VoiceNote {
    struct Prepared {
        let data: Data
        let mime: String
        /// false = não deu para converter: vai como arquivo de áudio comum (toca do mesmo jeito).
        let isPtt: Bool
        /// Duração em segundos, quando conhecida.
        let duration: Double?
    }

    static let opusMime = "audio/ogg; codecs=opus"

    /// Até quanto tempo o WhatsApp Web desenha as barrinhas do áudio (ele decodifica o arquivo
    /// inteiro na memória para isso; num áudio longo isso pesa demais no iPad).
    static let waveformLimit: Double = 180

    static func prepare(fileURL: URL, mime: String) async throws -> Prepared {
        try await Task.detached(priority: .userInitiated) {
            try prepareNow(fileURL: fileURL, mime: mime)
        }.value
    }

    private static func prepareNow(fileURL: URL, mime: String) throws -> Prepared {
        let original = try Data(contentsOf: fileURL, options: .mappedIfSafe)
        // Já é voz do WhatsApp (OGG/Opus): vai como está.
        if OggOpusInfo.isOpus(original) {
            return Prepared(data: original, mime: opusMime, isPtt: true, duration: OggOpusInfo.duration(original))
        }
        let cache = cacheURL(for: fileURL)
        if let cached = try? Data(contentsOf: cache), OggOpusInfo.isOpus(cached) {
            return Prepared(data: cached, mime: opusMime, isPtt: true, duration: OggOpusInfo.duration(cached))
        }
        do {
            let encoded = try encodeOpus(from: fileURL)
            try? FileManager.default.createDirectory(at: cache.deletingLastPathComponent(),
                                                     withIntermediateDirectories: true)
            try? encoded.data.write(to: cache, options: .atomic)
            return Prepared(data: encoded.data, mime: opusMime, isPtt: true, duration: encoded.duration)
        } catch {
            // Sem conversão: manda o arquivo original como áudio comum (não como voz).
            return Prepared(data: original, mime: baseMime(mime), isPtt: false, duration: nil)
        }
    }

    /// "audio/ogg; codecs=opus" → "audio/ogg".
    static func baseMime(_ mime: String) -> String {
        mime.split(separator: ";").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? mime
    }

    /// Cópia convertida guardada em Caches (some sozinha se o iPad precisar de espaço).
    /// O nome leva tamanho e data do original: trocou o arquivo, converte de novo.
    private static func cacheURL(for fileURL: URL) -> URL {
        let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let size = values?.fileSize ?? 0
        let stamp = Int(values?.contentModificationDate?.timeIntervalSince1970 ?? 0)
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("BSLCRM-voz", isDirectory: true)
            .appendingPathComponent("\(fileURL.deletingPathExtension().lastPathComponent)-\(size)-\(stamp).ogg")
    }

    struct ConversionError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Converte qualquer áudio que o iPad lê (MP3, M4A, WAV, AAC…) para OGG/Opus mono 48 kHz, 32 kbps.
    /// Lê o arquivo aos poucos: um áudio de 30 minutos não ocupa a memória de uma vez.
    static func encodeOpus(from url: URL) throws -> (data: Data, duration: Double) {
        let file = try AVAudioFile(forReading: url)
        let source = file.processingFormat
        guard let pcm = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 1,
                                      interleaved: false) else {
            throw ConversionError(message: "Formato de áudio indisponível.")
        }
        var description = AudioStreamBasicDescription(
            mSampleRate: 48_000, mFormatID: kAudioFormatOpus, mFormatFlags: 0, mBytesPerPacket: 0,
            mFramesPerPacket: 960, mBytesPerFrame: 0, mChannelsPerFrame: 1, mBitsPerChannel: 0, mReserved: 0)
        guard let opus = AVAudioFormat(streamDescription: &description),
              let resampler = AVAudioConverter(from: source, to: pcm),
              let encoder = AVAudioConverter(from: pcm, to: opus) else {
            throw ConversionError(message: "Este iPad não converte áudio para Opus.")
        }
        resampler.downmix = true
        if let rates = encoder.applicableEncodeBitRates?.map(\.intValue), !rates.isEmpty {
            encoder.bitRate = rates.contains(32_000) ? 32_000 : rates.min(by: { abs($0 - 32_000) < abs($1 - 32_000) })!
        }

        // 1) Arquivo → PCM 48 kHz mono, em blocos.
        let readCapacity: AVAudioFrameCount = 16_384
        guard let readBuffer = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: readCapacity),
              let chunk = AVAudioPCMBuffer(pcmFormat: pcm, frameCapacity: 960 * 50) else {
            throw ConversionError(message: "Sem memória para converter o áudio.")
        }
        var fileEnded = false
        var readError: Error?
        let readInput: AVAudioConverterInputBlock = { _, status in
            if fileEnded || file.framePosition >= file.length {
                fileEnded = true
                status.pointee = .endOfStream
                return nil
            }
            do {
                try file.read(into: readBuffer, frameCount: readCapacity)
            } catch {
                readError = error
                fileEnded = true
                status.pointee = .endOfStream
                return nil
            }
            if readBuffer.frameLength == 0 {
                fileEnded = true
                status.pointee = .endOfStream
                return nil
            }
            status.pointee = .haveData
            return readBuffer
        }

        // 2) PCM → pacotes Opus de 20 ms.
        var pcmEnded = false
        var totalFrames: Int64 = 0
        var resampleError: NSError?
        let encodeInput: AVAudioConverterInputBlock = { _, status in
            if pcmEnded {
                status.pointee = .endOfStream
                return nil
            }
            chunk.frameLength = 0
            let result = resampler.convert(to: chunk, error: &resampleError, withInputFrom: readInput)
            if result == .endOfStream || result == .error { pcmEnded = true }
            if chunk.frameLength == 0 {
                pcmEnded = true
                status.pointee = .endOfStream
                return nil
            }
            totalFrames += Int64(chunk.frameLength)
            status.pointee = .haveData
            return chunk
        }

        let maxPacket = max(encoder.maximumOutputPacketSize, 1_500)
        let output = AVAudioCompressedBuffer(format: opus, packetCapacity: 100, maximumPacketSize: maxPacket)
        var packets: [(Data, Int)] = []
        packets.reserveCapacity(4_096)
        while true {
            var encodeError: NSError?
            output.packetCount = 0
            output.byteLength = 0
            let result = encoder.convert(to: output, error: &encodeError, withInputFrom: encodeInput)
            if result == .error {
                if let encodeError { throw encodeError }
                throw ConversionError(message: "Falha ao converter o áudio.")
            }
            if let descriptions = output.packetDescriptions {
                for index in 0..<Int(output.packetCount) {
                    let packet = descriptions[index]
                    let start = Int(packet.mStartOffset)
                    let size = Int(packet.mDataByteSize)
                    guard size > 0 else { continue }
                    let bytes = Data(bytes: output.data.advanced(by: start), count: size)
                    let frames = packet.mVariableFramesInPacket > 0 ? Int(packet.mVariableFramesInPacket) : 960
                    packets.append((bytes, frames))
                }
            }
            if result == .endOfStream { break }
            if result == .inputRanDry, pcmEnded { break }
        }
        if let readError { throw readError }
        if let resampleError { throw resampleError }
        guard !packets.isEmpty, totalFrames > 0 else {
            throw ConversionError(message: "O áudio está vazio.")
        }

        let leading = Int(encoder.primeInfo.leadingFrames)
        let preSkip = UInt16(leading > 0 && leading < 20_000 ? leading : 312)
        var writer = OggOpusWriter(channels: 1, preSkip: preSkip, inputSampleRate: UInt32(source.sampleRate.rounded()))
        for (bytes, frames) in packets { writer.add(packet: bytes, sampleCount: frames) }
        let data = writer.finish(totalSamples: totalFrames)
        return (data, Double(totalFrames) / 48_000)
    }
}
