import Foundation
import SwiftUI
#if canImport(AVFoundation)
import AVFoundation
#endif

/// Vídeos de painel: arquivos guardados em "Vídeos de painel" (Documentos do app,
/// visível também no app Arquivos). Um .zip ou .rar importado vira uma pasta com o nome dele.
@MainActor
final class VideoLibrary: ObservableObject {
    struct Item: Identifiable, Hashable {
        let id: String          // caminho relativo à pasta raiz
        let url: URL
        let name: String
        let folder: String
        let size: Int
        let isVideo: Bool

        var mime: String {
            switch url.pathExtension.lowercased() {
            case "mov": return "video/quicktime"
            case "m4v": return "video/x-m4v"
            case "3gp": return "video/3gpp"
            case "webm": return "video/webm"
            case "jpg", "jpeg": return "image/jpeg"
            case "png": return "image/png"
            case "webp": return "image/webp"
            case "gif": return "image/gif"
            case "heic": return "image/heic"
            case "heif": return "image/heif"
            default: return "video/mp4"
            }
        }
    }

    nonisolated static let videoExtensions: Set<String> = ["mp4", "mov", "m4v", "3gp", "webm"]
    nonisolated static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "gif", "heic", "heif"]

    @Published private(set) var items: [Item] = []
    @Published private(set) var importing = false
    @Published private(set) var importStatus = ""

    let root: URL
    private let thumbsURL: URL
    /// Miniaturas na memória: o sistema descarta sozinho quando o iPad precisa de memória.
    private let thumbCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 120
        return cache
    }()

    /// Esvazia as miniaturas da memória (continuam salvas no disco).
    func releaseMemory() { thumbCache.removeAllObjects() }

    init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = documents.appendingPathComponent("Vídeos de painel", isDirectory: true)
        thumbsURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("video-thumbs", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: thumbsURL, withIntermediateDirectories: true)
        refresh()
    }

    var folders: [String] {
        var seen: [String] = []
        for item in items where !seen.contains(item.folder) { seen.append(item.folder) }
        return seen
    }

    // MARK: Lista

    func refresh() {
        items = Self.scan(root)
    }

    nonisolated static func scan(_ root: URL) -> [Item] {
        let keys: [URLResourceKey] = [.fileSizeKey, .isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys,
                                                              options: [.skipsHiddenFiles]) else { return [] }
        let rootPath = root.standardizedFileURL.path
        var found: [Item] = []
        for case let url as URL in enumerator {
            let ext = url.pathExtension.lowercased()
            let isVideo = videoExtensions.contains(ext)
            guard isVideo || imageExtensions.contains(ext) else { continue }
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile ?? true else { continue }
            var relative = url.standardizedFileURL.path
            if relative.hasPrefix(rootPath) { relative.removeFirst(rootPath.count) }
            relative = relative.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let folder = (relative as NSString).deletingLastPathComponent
            found.append(Item(id: relative, url: url,
                              name: (url.lastPathComponent as NSString).deletingPathExtension,
                              folder: folder.isEmpty ? "Geral" : folder.replacingOccurrences(of: "/", with: " › "),
                              size: values?.fileSize ?? 0, isVideo: isVideo))
        }
        return found.sorted {
            $0.folder == $1.folder
                ? $0.name.localizedStandardCompare($1.name) == .orderedAscending
                : $0.folder.localizedStandardCompare($1.folder) == .orderedAscending
        }
    }

    // MARK: Importar .zip / .rar

    /// Importa um .zip ou .rar: cada arquivo vira uma pasta com os vídeos e imagens de dentro.
    func importArchive(_ url: URL, completion: @escaping (Result<Int, Error>) -> Void) {
        guard !importing else { return }
        let isRar = url.pathExtension.lowercased() == "rar"
        let kind = isRar ? ".rar" : ".zip"
        importing = true
        importStatus = "Abrindo o \(kind)…"
        let root = self.root
        Task.detached(priority: .userInitiated) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let result: Result<Int, Error>
            do {
                let folderName = Self.safeName(url.deletingPathExtension().lastPathComponent)
                let base = root.appendingPathComponent(folderName.isEmpty ? "Importados" : folderName, isDirectory: true)
                let destination: (String) -> URL? = { name in
                    let parts = name.split(separator: "/").map(String.init)
                    guard let file = parts.last, !file.hasPrefix("."), !parts.contains("__MACOSX") else { return nil }
                    let ext = (file as NSString).pathExtension.lowercased()
                    guard Self.videoExtensions.contains(ext) || Self.imageExtensions.contains(ext) else { return nil }
                    var target = base
                    for part in parts where part != "." && part != ".." { target.appendPathComponent(Self.safeName(part)) }
                    return target
                }
                let extracted: [URL]
                if isRar {
                    extracted = try RarReader.extract(from: url, destination: destination, progress: { done in
                        if done % 5 == 0 {
                            Task { @MainActor in self.importStatus = "Extraindo \(done)…" }
                        }
                    })
                } else {
                    extracted = try ZipReader.extract(from: url, destination: destination, progress: { done, total in
                        if done % 5 == 0 {
                            Task { @MainActor in self.importStatus = "Extraindo \(done) de \(total)…" }
                        }
                    })
                }
                if extracted.isEmpty {
                    try? FileManager.default.removeItem(at: base)
                    throw ZipError(message: "Não encontrei vídeos nem imagens dentro desse \(kind).")
                }
                result = .success(extracted.count)
            } catch {
                result = .failure(error)
            }
            await MainActor.run {
                self.importing = false
                self.importStatus = ""
                self.refresh()
                completion(result)
            }
        }
    }

    struct ZipError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Nome seguro para arquivo/pasta (sem "..", barras ou caracteres de controle).
    nonisolated static func safeName(_ name: String) -> String {
        let cleaned = name.components(separatedBy: CharacterSet(charactersIn: "/\\:").union(.controlCharacters)).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty || cleaned == "." || cleaned == ".." { return "item" }
        return cleaned
    }

    // MARK: Apagar

    func delete(_ item: Item) {
        try? FileManager.default.removeItem(at: item.url)
        thumbCache.removeObject(forKey: item.id as NSString)
        refresh()
    }

    func deleteFolder(_ folder: String) {
        let relative = folder == "Geral" ? nil : folder.replacingOccurrences(of: " › ", with: "/")
        if let relative {
            try? FileManager.default.removeItem(at: root.appendingPathComponent(relative, isDirectory: true))
        } else {
            for item in items where item.folder == "Geral" { try? FileManager.default.removeItem(at: item.url) }
        }
        refresh()
    }

    // MARK: Miniaturas

    func cachedThumbnail(for item: Item) -> UIImage? { thumbCache.object(forKey: item.id as NSString) }

    func thumbnail(for item: Item) async -> UIImage? {
        if let cached = thumbCache.object(forKey: item.id as NSString) { return cached }
        let file = thumbsURL.appendingPathComponent(Self.thumbKey(item) + ".jpg")
        let image: UIImage? = await Task.detached(priority: .utility) {
            if let data = try? Data(contentsOf: file), let image = UIImage(data: data) { return image }
            guard let made = Self.makeThumbnail(item) else { return nil }
            try? made.jpegData(compressionQuality: 0.8)?.write(to: file)
            return made
        }.value
        if let image { thumbCache.setObject(image, forKey: item.id as NSString) }
        return image
    }

    nonisolated private static func thumbKey(_ item: Item) -> String {
        var hash: UInt64 = 1469598103934665603
        for byte in "\(item.id)#\(item.size)".utf8 { hash = (hash ^ UInt64(byte)) &* 1099511628211 }
        return String(hash, radix: 16)
    }

    nonisolated private static func makeThumbnail(_ item: Item) -> UIImage? {
        if !item.isVideo {
            guard let image = UIImage(contentsOfFile: item.url.path) else { return nil }
            return image.preparingThumbnail(of: CGSize(width: 480, height: 480 * image.size.height / max(image.size.width, 1)))
        }
        #if canImport(AVFoundation)
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: item.url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 480)
        for seconds in [1.0, 0.0] {
            if let cg = try? generator.copyCGImage(at: CMTime(seconds: seconds, preferredTimescale: 600), actualTime: nil) {
                return UIImage(cgImage: cg)
            }
        }
        #endif
        return nil
    }
}
