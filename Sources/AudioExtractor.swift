import Foundation
import AVFoundation

/// Extracts the audio track from a video file into an .m4a (AAC) using AVFoundation.
/// No ffmpeg needed because we keep the AAC stream (or let AVFoundation re-wrap it).
enum AudioExtractor {
    static func extractM4A(from videoURL: URL, to outputURL: URL) async throws {
        let asset = AVURLAsset(url: videoURL)
        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw NSError(domain: "AudioExtractor", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Couldn't create audio export session."])
        }
        try? FileManager.default.removeItem(at: outputURL)
        export.outputURL = outputURL
        export.outputFileType = .m4a

        await export.export()

        if export.status != .completed {
            throw export.error ?? NSError(domain: "AudioExtractor", code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Audio extraction failed."])
        }
    }
}
