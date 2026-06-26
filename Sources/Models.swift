import Foundation

/// What the user wants out the other end.
enum OutputFormat: String, CaseIterable, Identifiable {
    case videoMP4 = "Video (.mp4)"
    case audioM4A = "Audio (.m4a)"
    var id: String { rawValue }
}

/// A single download, observable so the UI can show live progress.
@MainActor
final class DownloadJob: ObservableObject, Identifiable {
    let id = UUID()
    let sourceURL: URL
    let format: OutputFormat

    @Published var status: Status = .resolving
    @Published var progress: Double = 0          // 0...1
    @Published var title: String = "Resolving…"
    @Published var savedFile: URL?               // final file in Documents

    enum Status: Equatable {
        case resolving          // extracting stream URL
        case downloading
        case processing         // e.g. extracting audio
        case done
        case failed(String)
    }

    init(sourceURL: URL, format: OutputFormat) {
        self.sourceURL = sourceURL
        self.format = format
    }
}
