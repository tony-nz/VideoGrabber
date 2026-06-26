import Foundation

/// Where finished files live. The app's Documents folder is exposed to the
/// Files app via Info.plist (UIFileSharingEnabled + LSSupportsOpeningDocumentsInPlace),
/// so anything here shows up under "On My iPhone › VideoGrabber".
enum FileStore {
    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Builds a safe, unique destination URL for a title + extension.
    static func destination(title: String, ext: String) -> URL {
        let safe = title
            .components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>"))
            .joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let base = safe.isEmpty ? "download" : String(safe.prefix(80))
        var url = documents.appendingPathComponent(base).appendingPathExtension(ext)
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = documents.appendingPathComponent("\(base) \(n)").appendingPathExtension(ext)
            n += 1
        }
        return url
    }

    static func existingFiles() -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: documents, includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles])) ?? []
    }
}
