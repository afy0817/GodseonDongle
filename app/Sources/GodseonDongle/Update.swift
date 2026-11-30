// SPDX-FileCopyrightText: 2026 GodSeon
// SPDX-License-Identifier: MIT

import AppKit
import Foundation

/// Checking for a new version (stage 1): asks GitHub for this repository's latest release once at
/// launch (Settings > 앱 업데이트 > 켤 때 새 버전 확인, on by default) and on 지금 확인, and compares
/// it with AppInfo.version. A newer release puts a dot on the toolbar's Settings button, an item in
/// the menu bar menu, a notice under the window's content (found at launch only) and 받기 · 릴리스
/// 노트 · 이 버전 건너뛰기 in Settings. 받기 opens the release's app zip in the default browser;
/// replacing the app stays the user's (installing from the app would be stage 2).
///
/// Everything in this enum is pure and tested (app/Tests): versions, GitHub's answer, what 받기
/// opens, when the dot and the notice show, and the lines in Settings. Updater makes the request
/// and keeps the state.
enum Update {
    /// The releases .github/workflows/build.yml publishes for each v* tag.
    static let latestAPI = URL(string: "https://api.github.com/repos/afy0817/GodseonDongle/releases/latest")!

    struct Asset: Equatable {
        let name: String
        let url: URL
    }

    /// The latest published release (GitHub leaves drafts and pre-releases out of releases/latest).
    struct Release: Equatable {
        /// "0.3.3": the tag without its v.
        let version: String
        let tag: String
        /// The release page: its notes and every file.
        let page: URL
        /// "2026-11-27" (UTC); nil when GitHub did not say.
        let date: String?
        let assets: [Asset]
    }

    // MARK: Versions

    /// "v0.3.3", " 0.3.3 ", "0.3.3-beta.1" -> (0, 3, 3); nil for anything that is not x.y.z.
    static func parseVersion(_ text: String) -> (Int, Int, Int)? {
        let core = withoutV(text).prefix { $0 != "-" && $0 != "+" }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard !part.isEmpty, part.allSatisfy({ ("0"..."9").contains($0) }), let number = Int(part) else { return nil }
            numbers.append(number)
        }
        return (numbers[0], numbers[1], numbers[2])
    }

    /// latest is a higher x.y.z than current. At the same numbers a release is newer than a
    /// pre-release of them (x.y.z-beta), never the other way round. build_app.sh puts the bare tag
    /// in Info.plist (git describe --abbrev=0), so a local build after v0.3.3 is 0.3.3 too.
    static func isNewer(_ latest: String, than current: String) -> Bool {
        guard let new = parseVersion(latest), let old = parseVersion(current) else { return false }
        if new != old { return new > old }
        return !isPrerelease(latest) && isPrerelease(current)
    }

    /// x.y.z-something; x.y.z+build is not one.
    private static func isPrerelease(_ text: String) -> Bool {
        withoutV(text).drop { $0 != "-" && $0 != "+" }.first == "-"
    }

    private static func withoutV(_ text: String) -> Substring {
        let trimmed = Substring(text.trimmingCharacters(in: .whitespaces))
        return trimmed.hasPrefix("v") ? trimmed.dropFirst() : trimmed
    }

    // MARK: GitHub's answer

    /// The app opens pages and files on github.com only.
    static func gitHubURL(_ value: Any?) -> URL? {
        guard let text = value as? String, text.hasPrefix("https://github.com/"), let url = URL(string: text) else { return nil }
        return url
    }

    /// The request: GitHub's JSON, and nothing about the app or the Mac. URLSession's own user agent
    /// would carry the app's version and its Accept-Language the Mac's languages, so both are set
    /// (URLSession adds only Accept-Encoding and Connection besides).
    static var request: URLRequest {
        var request = URLRequest(url: latestAPI, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("GodseonDongle", forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        return request
    }

    struct HTTPStatus: Error, Equatable {
        let code: Int
    }

    /// The answer to `request`: 404 means the repository has no release yet (nil, nothing newer);
    /// any other status that is not 2xx throws.
    static func release(response: URLResponse, data: Data) throws -> Release? {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 404 { return nil }
        guard (200..<300).contains(code) else { throw HTTPStatus(code: code) }
        return release(json: try? JSONSerialization.jsonObject(with: data))
    }

    /// GitHub's releases/latest answer as a Release; nil for anything else (an error message, a
    /// draft, a tag that is not x.y.z, a page off github.com). Files off github.com are left out.
    static func release(json: Any?) -> Release? {
        guard let object = json as? [String: Any], let tag = object["tag_name"] as? String,
              parseVersion(tag) != nil, let page = gitHubURL(object["html_url"]),
              object["draft"] as? Bool != true else { return nil }
        let assets = (object["assets"] as? [Any] ?? []).compactMap { item -> Asset? in
            guard let asset = item as? [String: Any], let name = asset["name"] as? String,
                  let url = gitHubURL(asset["browser_download_url"]) else { return nil }
            return Asset(name: name, url: url)
        }
        // "2026-11-27T01:47:47Z" -> "2026-11-27"
        let published = String((object["published_at"] as? String ?? "").prefix(10))
        let isDate = published.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}$", options: .regularExpression) != nil
        return Release(version: String(withoutV(tag)), tag: tag, page: page, date: isDate ? published : nil, assets: assets)
    }

    /// What 받기 opens: the app zip the workflow attaches (GodseonDongle-<version>.zip; the release's
    /// other file is the VM image's source), else the release page. The app runs only on Apple
    /// Silicon Macs, so one zip fits every Mac it runs on.
    static func downloadURL(_ release: Release) -> URL {
        release.assets.first { $0.name.hasPrefix("GodseonDongle-") && $0.name.hasSuffix(".zip") }?.url ?? release.page
    }

    // MARK: State

    /// One check in this run.
    enum Check: Equatable {
        case idle
        case checking
        /// nil: the repository has no published release.
        case done(Release?, at: Date)
        /// A short reason (see reason(_:)).
        case failed(String, at: Date)
    }

    /// The dot, the menu bar item and the notice: a newer release, unless the user skipped that
    /// version (a newer one than the skipped version shows again).
    static func pending(_ check: Check, current: String, skipped: String?) -> Release? {
        guard case .done(let release?, _) = check, isNewer(release.version, than: current),
              release.version != skipped else { return nil }
        return release
    }

    /// The reason Settings shows for a failed check: "HTTP 403", "timeout", "offline".
    static func reason(_ error: Error) -> String {
        if let status = error as? HTTPStatus { return "HTTP \(status.code)" }
        guard let error = error as? URLError else { return "error" }
        switch error.code {
        case .timedOut: return "timeout"
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff: return "offline"
        case .cannotFindHost, .dnsLookupFailed: return "DNS"
        default: return "URLError \(error.code.rawValue)"
        }
    }

    // MARK: Settings

    enum Tone {
        case ok, new, busy, muted, bad
    }

    /// Settings' 앱 업데이트 section.
    struct Line: Equatable {
        var tone: Tone
        var title: String
        var detail: String
        /// A newer release, skipped or not: 받기 · 릴리스 노트 · 이 버전 건너뛰기 show.
        var release: Release? = nil
        /// That release is the skipped version.
        var skipped = false
    }

    /// "09:05" in the Mac's time zone.
    static func clock(_ date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    static func line(_ check: Check, current: String, skipped: String?, auto: Bool) -> Line {
        let name = "GodseonDongle \(current)"
        guard parseVersion(current) != nil else {
            return Line(tone: .muted, title: name, detail: t("버전이 없는 빌드라 새 버전을 확인하지 않아요."))
        }
        switch check {
        case .idle:
            return Line(tone: .muted, title: name,
                        detail: auto ? t("새 버전을 확인하는 중…") : t("켤 때 확인이 꺼져 있어요. ‘지금 확인’을 누르면 확인해요."))
        case .checking:
            return Line(tone: .busy, title: name, detail: t("새 버전을 확인하는 중…"))
        case .failed(let reason, _):
            return Line(tone: .bad, title: name, detail: t("확인하지 못했어요 (\(reason)). 인터넷 연결을 확인하고 다시 해 보세요."))
        case .done(let release, let at):
            guard let release, isNewer(release.version, than: current) else {
                return Line(tone: .ok, title: t("GodseonDongle \(current) · 최신 버전이에요"),
                            detail: t("\(clock(at))에 GitHub 릴리스에서 확인했어요"))
            }
            let isSkipped = release.version == skipped
            var detail = release.date.map { t("지금 쓰는 버전 \(current) · \($0) 공개") } ?? t("지금 쓰는 버전 \(current)")
            if isSkipped { detail += " · " + t("건너뛴 버전이라 알림을 띄우지 않아요") }
            return Line(tone: isSkipped ? .muted : .new, title: t("새 버전 \(release.version)"), detail: detail,
                        release: release, skipped: isSkipped)
        }
    }
}

/// The update check's two choices in UserDefaults: UpdateCheck, saved only as false (no key is
/// on, the default), and SkippedUpdate, the version 이 버전 건너뛰기 hid.
struct UpdateSettings: Equatable {
    var auto: Bool
    var skipped: String?

    static let autoKey = "UpdateCheck"
    static let skippedKey = "SkippedUpdate"

    static func load(from defaults: UserDefaults = .standard) -> UpdateSettings {
        let skipped = defaults.string(forKey: skippedKey)?.trimmingCharacters(in: .whitespaces) ?? ""
        return UpdateSettings(auto: defaults.object(forKey: autoKey) as? Bool ?? true, skipped: skipped.isEmpty ? nil : skipped)
    }

    static func setAuto(_ on: Bool, in defaults: UserDefaults = .standard) {
        if on { defaults.removeObject(forKey: autoKey) } else { defaults.set(false, forKey: autoKey) }
    }

    /// nil shows every newer version again.
    static func setSkipped(_ version: String?, in defaults: UserDefaults = .standard) {
        let version = version?.trimmingCharacters(in: .whitespaces) ?? ""
        if version.isEmpty { defaults.removeObject(forKey: skippedKey) } else { defaults.set(version, forKey: skippedKey) }
    }
}

/// The update check's state for the window, Settings and the menu bar: one per app (AppDelegate).
@MainActor
final class Updater: ObservableObject {
    @Published private(set) var check: Update.Check = .idle
    @Published private(set) var settings: UpdateSettings
    /// The notice under the window's content: set when the check at launch finds a newer
    /// release; 닫기 clears it for this run, and so does 이 버전 건너뛰기.
    @Published var noticeOpen = false
    /// Set by the menu bar item: the window opens Settings (at 앱 업데이트) when it appears.
    @Published var settingsRequested = false

    /// This build's version. A bare `swift run` has "?", which is never checked.
    let current: String
    private let defaults: UserDefaults

    init(current: String = AppInfo.version, defaults: UserDefaults = .standard) {
        self.current = current
        self.defaults = defaults
        settings = UpdateSettings.load(from: defaults)
    }

    var canCheck: Bool { Update.parseVersion(current) != nil }
    var pending: Update.Release? { Update.pending(check, current: current, skipped: settings.skipped) }
    var line: Update.Line { Update.line(check, current: current, skipped: settings.skipped, auto: settings.auto) }

    /// Once, when the app has launched.
    func checkAtLaunch() {
        guard settings.auto else { return }
        Task { await run(atLaunch: true) }
    }

    func checkNow() {
        Task { await run(atLaunch: false) }
    }

    func setAuto(_ on: Bool) {
        UpdateSettings.setAuto(on, in: defaults)
        settings = UpdateSettings.load(from: defaults)
    }

    func skip(_ version: String?) {
        UpdateSettings.setSkipped(version, in: defaults)
        settings = UpdateSettings.load(from: defaults)
        if version != nil { noticeOpen = false }
    }

    /// 받기 and 릴리스 노트: the default browser, for github.com only.
    func open(_ url: URL) {
        guard Update.gitHubURL(url.absoluteString) != nil else { return }
        NSWorkspace.shared.open(url)
    }

    private func run(atLaunch: Bool) async {
        guard canCheck, check != .checking else { return }
        check = .checking
        do {
            let (data, response) = try await (atLaunch ? Self.launchSession : Self.session).data(for: Update.request)
            let release = try Update.release(response: response, data: data)
            check = .done(release, at: Date())
            if atLaunch { noticeOpen = true }
        } catch {
            check = .failed(Update.reason(error), at: Date())
        }
    }

    /// 15 seconds at most, no cookies or cache on disk.
    private static func makeSession(waiting: Bool) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 15
        configuration.waitsForConnectivity = waiting
        return URLSession(configuration: configuration)
    }

    /// 지금 확인 fails at once while the Mac is offline.
    private static let session = makeSession(waiting: false)
    /// At launch (often at login, while Wi-Fi may still be joining) the check waits for a
    /// network within the same 15 seconds.
    private static let launchSession = makeSession(waiting: true)
}
