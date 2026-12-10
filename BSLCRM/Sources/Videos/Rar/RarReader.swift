import Foundation

/// Lê arquivos .rar (RAR 4 e RAR 5) com a biblioteca UnRAR, pela ponte em C `bsl_unrar.h`.
enum RarReader {
    struct RarError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Extrai os itens do .rar. `destination` recebe o caminho dentro do arquivo e devolve onde gravar
    /// (nil = pular). `progress` recebe quantos já foram extraídos. Devolve os arquivos gravados.
    static func extract(from url: URL, destination: (String) -> URL?, progress: (Int) -> Void) throws -> [URL] {
        var openError: Int32 = 0
        guard let handle = bsl_rar_open(url.path, &openError) else {
            throw RarError(message: message(for: Int(openError)))
        }
        defer { bsl_rar_close(handle) }

        let fm = FileManager.default
        var extracted: [URL] = []
        var sawPassword = false
        var nameBuffer = [CChar](repeating: 0, count: 8192)
        while true {
            var size: UInt64 = 0
            var isDir: Int32 = 0
            var encrypted: Int32 = 0
            let read = bsl_rar_next(handle, &nameBuffer, Int32(nameBuffer.count), &size, &isDir, &encrypted)
            if read == 10 { break }
            if read != 0 { throw RarError(message: message(for: Int(read))) }
            let name = nameBuffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
                .replacingOccurrences(of: "\\", with: "/")

            guard isDir == 0, encrypted == 0, let target = destination(name) else {
                if encrypted != 0 { sawPassword = true }
                let skip = bsl_rar_skip(handle)
                if skip != 0 { throw RarError(message: message(for: Int(skip))) }
                continue
            }

            // Grava com nome provisório só com letras simples e depois renomeia:
            // assim nomes com acento ficam certos em qualquer configuração do sistema.
            let folder = target.deletingLastPathComponent()
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let temp = folder.appendingPathComponent(".bsl-rar-\(UUID().uuidString)")
            let result = bsl_rar_extract(handle, temp.path)
            if result != 0 {
                try? fm.removeItem(at: temp)
                // A UnRAR não continua depois de um erro de gravação: fica com o que já foi extraído.
                if result == 16, !extracted.isEmpty { break }
                throw RarError(message: message(for: Int(result)))
            }
            try? fm.removeItem(at: target)
            try fm.moveItem(at: temp, to: target)
            extracted.append(target)
            progress(extracted.count)
        }
        if extracted.isEmpty && sawPassword {
            throw RarError(message: "Esse .rar tem senha. Extraia no computador e mande os arquivos sem senha.")
        }
        return extracted
    }

    static func message(for code: Int) -> String {
        switch code {
        case 11: return "Memória insuficiente para abrir o .rar."
        case 12, 13: return "O .rar está danificado ou incompleto (baixou inteiro?)."
        case 14: return "Esse arquivo não é um .rar válido."
        case 15: return "Não consegui abrir o .rar."
        case 16, 19: return "Não consegui gravar os arquivos (falta espaço no iPad?)."
        case 18: return "Erro lendo o .rar (baixou inteiro? se for dividido em partes, junte num só)."
        case 22, 24: return "Esse .rar tem senha. Extraia no computador e mande os arquivos sem senha."
        case 25: return "Esse .rar foi compactado com um dicionário grande demais para o iPad."
        default: return "Não consegui extrair o .rar (erro \(code))."
        }
    }
}
