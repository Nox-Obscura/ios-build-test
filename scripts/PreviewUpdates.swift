// XWinCode Preview update integration. GPL-3.0-or-later.
import SwiftUI
import UIKit

struct PreviewUpdatePrompt: ViewModifier {
    var enabled: Bool
    @Environment(\.scenePhase) private var phase
    @State private var lastCheck = Date.distantPast
    @State private var promptedVersion: String?
    @State private var update: PreviewRelease?

    func body(content: Content) -> some View {
        content
            .task(id: enabled && phase == .active) {
                guard enabled, phase == .active,
                      Date().timeIntervalSince(lastCheck) >= 900 else { return }
                lastCheck = Date()
                do {
                    guard let release = try await PreviewRelease.check(),
                          !Task.isCancelled, promptedVersion != release.version else { return }
                    promptedVersion = release.version
                    update = release
                } catch {
                    // A network error should never interrupt a preview session.
                }
            }
            .alert("XWinCode Preview 有新版", isPresented: Binding(
                get: { update != nil },
                set: { if !$0 { update = nil } }
            ), presenting: update) { release in
                Button("用 SideStore 更新") { UIApplication.shared.open(release.sideStoreURL) }
                Button("稍后", role: .cancel) {}
            } message: { release in
                Text("版本 \(release.version)")
            }
    }
}

private struct PreviewRelease: Decodable {
    static let source = URL(string: "https://raw.githubusercontent.com/Nox-Obscura/ios-build-test/xwincode-preview-feed/source.json")!
    static let releases = "https://github.com/Nox-Obscura/ios-build-test/releases/download/"
    static let bundleID = "dev.xwincode.preview"

    let version: String
    let buildVersion: String
    let downloadURL: URL

    private struct Source: Decodable {
        struct App: Decodable {
            let bundleIdentifier: String
            let versions: [PreviewRelease]
        }
        let apps: [App]
    }

    var sideStoreURL: URL {
        var link = URLComponents()
        link.scheme = "sidestore"
        link.host = "install"
        link.queryItems = [URLQueryItem(name: "url", value: downloadURL.absoluteString)]
        return link.url!
    }

    static func check() async throws -> PreviewRelease? {
        let request = URLRequest(url: source, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 100_000 else { return nil }
        let feed = try JSONDecoder().decode(Source.self, from: data)
        let installed = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let currentBuild = Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0
        guard let candidate = feed.apps.first(where: { $0.bundleIdentifier == bundleID })?.versions.first,
              let build = Int(candidate.buildVersion), build > currentBuild,
              candidate.version.compare(installed, options: .numeric) == .orderedDescending,
              candidate.version == "2.1.\(build)",
              candidate.downloadURL.absoluteString == releases + "xwincode-preview-v\(candidate.version)/XWinCodePreview.ipa"
        else { return nil }
        return candidate
    }
}
