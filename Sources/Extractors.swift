import Foundation
import YouTubeKit   // SwiftPM dependency: https://github.com/alexeichhorn/YouTubeKit

/// The result of resolving a page URL into something downloadable.
struct ResolvedStream {
    let remoteURL: URL          // direct media URL to download
    let title: String
    let isVideo: Bool           // true = has video track, false = audio-only
    let suggestedExtension: String
}

enum ExtractError: LocalizedError {
    case unsupportedSite
    case noSuitableStream
    case network(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedSite:  return "This site isn't supported on-device. (YouTube and X/Twitter are.)"
        case .noSuitableStream: return "Couldn't find a downloadable stream. The site may have changed."
        case .network(let m):   return "Network error: \(m)"
        }
    }
}

/// Anything that can turn a page URL into a ResolvedStream.
/// Add new sites by implementing this — or, later, a single `BackendExtractor`
/// that POSTs the URL to a yt-dlp server and returns the resulting file URL.
protocol Extractor {
    func canHandle(_ url: URL) -> Bool
    func resolve(_ url: URL, wantVideo: Bool) async throws -> ResolvedStream
}

/// Picks the right extractor for a given URL.
struct ExtractorRegistry {
    static let all: [Extractor] = [YouTubeExtractor(), TwitterExtractor()]

    static func extractor(for url: URL) -> Extractor? {
        all.first { $0.canHandle(url) }
    }
}

// MARK: - YouTube

/// Uses YouTubeKit, which ports yt-dlp's signature-deciphering logic to Swift.
/// This is the piece that breaks when YouTube changes things — fix it by
/// bumping the YouTubeKit package version in Xcode.
struct YouTubeExtractor: Extractor {
    func canHandle(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host.contains("youtube.com") || host.contains("youtu.be")
    }

    func resolve(_ url: URL, wantVideo: Bool) async throws -> ResolvedStream {
        let yt = YouTube(url: url)
        let streams = try await yt.streams
        let title = (try? await yt.metadata)?.title ?? "YouTube video"

        if wantVideo {
            // Progressive = single file with both audio + video (maxes ~720p on YT).
            // Higher resolutions are adaptive and need muxing (ffmpeg) — out of scope on-device.
            guard let best = streams
                .filterVideoAndAudio()
                .filter({ $0.fileExtension == .mp4 })
                .highestResolutionStream()
            else { throw ExtractError.noSuitableStream }
            return ResolvedStream(remoteURL: best.url, title: title, isVideo: true, suggestedExtension: "mp4")
        } else {
            // Prefer an .mp4/.m4a audio stream so it's already AAC — no transcoding needed.
            guard let best = streams
                .filterAudioOnly()
                .filter({ $0.fileExtension == .m4a || $0.fileExtension == .mp4 })
                .highestAudioBitrateStream()
            else { throw ExtractError.noSuitableStream }
            return ResolvedStream(remoteURL: best.url, title: title, isVideo: false, suggestedExtension: "m4a")
        }
    }
}

// MARK: - Twitter / X

/// Best-effort on-device extraction via Twitter's public syndication endpoint,
/// which returns media variants for a tweet without auth. This endpoint is
/// undocumented and changes occasionally; if it stops working, this is where to look.
struct TwitterExtractor: Extractor {
    func canHandle(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host.contains("twitter.com") || host.contains("x.com")
    }

    func resolve(_ url: URL, wantVideo: Bool) async throws -> ResolvedStream {
        guard let id = Self.tweetID(from: url) else { throw ExtractError.noSuitableStream }

        // The syndication API needs a token derived from the tweet id.
        let token = Self.syndicationToken(for: id)
        var comps = URLComponents(string: "https://cdn.syndication.twimg.com/tweet-result")!
        comps.queryItems = [
            .init(name: "id", value: id),
            .init(name: "token", value: token),
            .init(name: "lang", value: "en"),
        ]
        guard let apiURL = comps.url else { throw ExtractError.noSuitableStream }

        var req = URLRequest(url: apiURL)
        req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw ExtractError.network("syndication HTTP \((resp as? HTTPURLResponse)?.statusCode ?? -1)")
        }

        // Walk the JSON for the highest-bitrate mp4 variant.
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let best = Self.bestMP4Variant(in: root)
        else { throw ExtractError.noSuitableStream }

        let title = (root["text"] as? String).map { String($0.prefix(60)) } ?? "X video"
        return ResolvedStream(remoteURL: best, title: title, isVideo: true, suggestedExtension: "mp4")
    }

    // MARK: helpers

    static func tweetID(from url: URL) -> String? {
        // .../status/1234567890  (optionally with trailing path or query)
        let parts = url.pathComponents
        if let i = parts.firstIndex(of: "status"), i + 1 < parts.count {
            return parts[i + 1].components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        }
        return nil
    }

    /// Twitter derives the syndication token from the tweet id (id / 1e15 * π, base-36).
    static func syndicationToken(for id: String) -> String {
        guard let n = Double(id) else { return "0" }
        let v = (n / 1e15) * Double.pi
        let frac = v - v.rounded(.down)
        // base-36 of the fractional digits, matching observed client behavior
        let scaled = UInt64((frac * 1e15).rounded())
        return String(scaled, radix: 36).replacingOccurrences(of: "0", with: "")
    }

    /// Depth-first search for video_info.variants[].url where content_type is mp4,
    /// choosing the highest bitrate.
    static func bestMP4Variant(in json: Any) -> URL? {
        var best: (Int, URL)?
        func walk(_ node: Any) {
            if let dict = node as? [String: Any] {
                if let variants = (dict["video_info"] as? [String: Any])?["variants"] as? [[String: Any]] {
                    for v in variants where (v["content_type"] as? String) == "video/mp4" {
                        if let s = v["url"] as? String, let u = URL(string: s) {
                            let br = (v["bitrate"] as? Int) ?? 0
                            if best == nil || br > best!.0 { best = (br, u) }
                        }
                    }
                }
                dict.values.forEach(walk)
            } else if let arr = node as? [Any] {
                arr.forEach(walk)
            }
        }
        walk(json)
        return best?.1
    }
}
