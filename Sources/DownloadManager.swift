import Foundation

/// Orchestrates the full pipeline: resolve → download → (optional) audio extract → save.
@MainActor
final class DownloadManager: ObservableObject {
    @Published var jobs: [DownloadJob] = []

    func enqueue(urlString: String, format: OutputFormat) {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.hasPrefix("http") == true else {
            let job = DownloadJob(sourceURL: URL(string: "about:blank")!, format: format)
            job.status = .failed("That doesn't look like a valid link.")
            jobs.insert(job, at: 0)
            return
        }

        let job = DownloadJob(sourceURL: url, format: format)
        jobs.insert(job, at: 0)
        Task { await run(job) }
    }

    private func run(_ job: DownloadJob) async {
        do {
            guard let extractor = ExtractorRegistry.extractor(for: job.sourceURL) else {
                throw ExtractError.unsupportedSite
            }

            // 1. Resolve a direct media URL.
            job.status = .resolving
            let wantVideo = (job.format == .videoMP4)
            let resolved = try await extractor.resolve(job.sourceURL, wantVideo: wantVideo)
            job.title = resolved.title

            // 2. Download it.
            job.status = .downloading
            let downloader = Downloader()
            let tmpDest = FileStore.destination(title: resolved.title, ext: resolved.suggestedExtension)
            let downloaded = try await downloader.download(from: resolved.remoteURL, to: tmpDest) { p in
                Task { @MainActor in job.progress = p }
            }

            // 3. If they wanted audio but we grabbed a video container, extract the audio.
            if job.format == .audioM4A && resolved.isVideo {
                job.status = .processing
                let audioDest = FileStore.destination(title: resolved.title, ext: "m4a")
                try await AudioExtractor.extractM4A(from: downloaded, to: audioDest)
                try? FileManager.default.removeItem(at: downloaded)
                job.savedFile = audioDest
            } else {
                job.savedFile = downloaded
            }

            job.progress = 1
            job.status = .done
        } catch {
            job.status = .failed(error.localizedDescription)
        }
    }
}
