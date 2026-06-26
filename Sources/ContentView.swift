import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject var manager: DownloadManager
    @State private var urlText = ""
    @State private var format: OutputFormat = .videoMP4
    @State private var shareItem: ShareItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("Link") {
                    TextField("Paste a YouTube or X/Twitter link", text: $urlText, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Button {
                        if let s = UIPasteboard.general.string { urlText = s }
                    } label: {
                        Label("Paste from clipboard", systemImage: "doc.on.clipboard")
                    }
                }

                Section("Format") {
                    Picker("Save as", selection: $format) {
                        ForEach(OutputFormat.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Button {
                        manager.enqueue(urlString: urlText, format: format)
                        urlText = ""
                        hideKeyboard()
                    } label: {
                        Label("Download", systemImage: "arrow.down.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(urlText.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                if !manager.jobs.isEmpty {
                    Section("Downloads") {
                        ForEach(manager.jobs) { job in
                            JobRow(job: job) { shareItem = ShareItem(url: $0) }
                        }
                    }
                }
            }
            .navigationTitle("Video Grabber")
            .sheet(item: $shareItem) { ShareSheet(items: [$0.url]) }
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private struct JobRow: View {
    @ObservedObject var job: DownloadJob
    var onShare: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(job.title).font(.subheadline).lineLimit(2)
            switch job.status {
            case .resolving:
                Label("Finding stream…", systemImage: "magnifyingglass").font(.caption).foregroundStyle(.secondary)
            case .downloading:
                ProgressView(value: job.progress) {
                    Text("Downloading \(Int(job.progress * 100))%").font(.caption)
                }
            case .processing:
                Label("Extracting audio…", systemImage: "waveform").font(.caption).foregroundStyle(.secondary)
            case .done:
                if let file = job.savedFile {
                    Button {
                        onShare(file)
                    } label: {
                        Label("Saved — Share / Save to Files", systemImage: "square.and.arrow.up")
                            .font(.caption)
                    }
                }
            case .failed(let msg):
                Label(msg, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.red)
            }
        }
        .padding(.vertical, 2)
    }
}

/// UIKit share sheet — lets you "Save to Files", save to Photos, AirDrop, etc.
private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

/// Wraps a file URL so it can drive `.sheet(item:)` without retroactively
/// conforming Foundation's `URL` to `Identifiable`.
private struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}
