// SPDX-FileCopyrightText: 2026 GodSeon
// SPDX-License-Identifier: MIT

import XCTest
@testable import GodseonDongle

/// The update check (Update.swift): versions, GitHub's answer, what 받기 opens, the dot and the
/// notice, the lines in Settings and the two saved choices. The lines are Korean here: a test run
/// has no English table, so t() gives the source string.
final class UpdateTests: XCTestCase {
    private func asset(_ name: String) -> [String: Any] {
        ["name": name, "browser_download_url": "https://github.com/afy0817/GodseonDongle/releases/download/v0.3.3/\(name)"]
    }

    /// A trimmed releases/latest answer, as GitHub sends it.
    private var github: [String: Any] {
        [
            "tag_name": "v0.3.3",
            "html_url": "https://github.com/afy0817/GodseonDongle/releases/tag/v0.3.3",
            "draft": false,
            "prerelease": false,
            "published_at": "2026-11-27T01:47:47Z",
            "assets": [asset("GodseonDongle-0.3.3.dmg"), asset("vm_assets-sources.tar.gz")],
        ]
    }

    private func changed(_ key: String, _ value: Any?) -> [String: Any] {
        var answer = github
        answer[key] = value
        return answer
    }

    private var release: Update.Release { Update.release(json: github)! }

    func testVersions() {
        XCTAssert(Update.parseVersion("v0.3.10")! == (0, 3, 10))
        XCTAssert(Update.parseVersion(" 0.3.3 ")! == (0, 3, 3))
        XCTAssert(Update.parseVersion("0.4.0-beta.1")! == (0, 4, 0))
        XCTAssert(Update.parseVersion("0.4.0+build.7")! == (0, 4, 0))
        for text in ["0.3", "?", "", "latest", "v", "0.3.x", "0..3", "1.2.3.4", "-1.2.3", "99999999999999999999.0.0"] {
            XCTAssertNil(Update.parseVersion(text), text)
        }
        XCTAssertTrue(Update.isNewer("0.3.3", than: "0.3.2"))
        XCTAssertTrue(Update.isNewer("v0.10.0", than: "0.9.9"), "numbers, not text")
        XCTAssertTrue(Update.isNewer("1.0.0", than: "0.99.99"))
        XCTAssertFalse(Update.isNewer("0.3.3", than: "0.3.3"))
        XCTAssertFalse(Update.isNewer("0.3.2", than: "0.3.3"), "an older release (a build ahead of it)")
        XCTAssertFalse(Update.isNewer("0.4.0-beta", than: "0.4.0"))
        XCTAssertTrue(Update.isNewer("0.4.0", than: "0.4.0-beta"))
        XCTAssertFalse(Update.isNewer("0.4.0-beta.2", than: "0.4.0-beta.1"), "pre-releases of the same numbers are not ordered")
        XCTAssertFalse(Update.isNewer("0.4.0+build.2", than: "0.4.0"), "build metadata is not a newer version")
        XCTAssertTrue(Update.isNewer("0.4.0-beta", than: "0.3.3"), "higher numbers win")
        XCTAssertFalse(Update.isNewer("v1", than: "0.3.3"), "not a version")
        XCTAssertFalse(Update.isNewer("0.3.3", than: "?"), "a bare swift run")
        XCTAssertTrue(Update.isNewer("0.3.3", than: "0.0.0"), "a build without a v tag in its history")
    }

    func testGitHubAnswer() throws {
        let release = try XCTUnwrap(Update.release(json: github))
        XCTAssertEqual(release.version, "0.3.3")
        XCTAssertEqual(release.tag, "v0.3.3")
        XCTAssertEqual(release.page.absoluteString, "https://github.com/afy0817/GodseonDongle/releases/tag/v0.3.3")
        XCTAssertEqual(release.date, "2026-11-27")
        XCTAssertEqual(release.assets.map(\.name), ["GodseonDongle-0.3.3.dmg", "vm_assets-sources.tar.gz"])

        XCTAssertNil(Update.release(json: nil))
        XCTAssertNil(Update.release(json: ["message": "API rate limit exceeded"]))
        XCTAssertNil(Update.release(json: [github]), "not an object")
        XCTAssertNil(Update.release(json: changed("draft", true)))
        XCTAssertNil(Update.release(json: changed("tag_name", "nightly")))
        XCTAssertNil(Update.release(json: changed("tag_name", 3)))
        XCTAssertNil(Update.release(json: changed("html_url", "https://example.com/x")), "only GitHub pages")
        XCTAssertNil(Update.release(json: changed("html_url", "http://github.com/afy0817/GodseonDongle")), "https only")
        XCTAssertEqual(Update.release(json: changed("draft", nil))?.version, "0.3.3", "no draft field")

        var odd = changed("published_at", nil)
        odd["assets"] = [["name": "x.dmg", "browser_download_url": "https://evil.example/x.dmg"], "?", ["name": 3]]
        let oddRelease = try XCTUnwrap(Update.release(json: odd))
        XCTAssertNil(oddRelease.date)
        XCTAssertEqual(oddRelease.assets, [], "only GitHub downloads")
        XCTAssertNil(Update.release(json: changed("published_at", "yesterday"))?.date)
        XCTAssertEqual(Update.release(json: changed("assets", nil))?.assets, [])
    }

    func testAnswerStatus() throws {
        func response(_ code: Int) -> HTTPURLResponse {
            HTTPURLResponse(url: Update.latestAPI, statusCode: code, httpVersion: "HTTP/1.1", headerFields: nil)!
        }
        let data = try JSONSerialization.data(withJSONObject: github)
        XCTAssertEqual(try Update.release(response: response(200), data: data), release)
        XCTAssertNil(try Update.release(response: response(404), data: Data(#"{"message":"Not Found"}"#.utf8)),
                     "no release yet: nothing newer")
        XCTAssertNil(try Update.release(response: response(200), data: Data("<html>".utf8)), "not JSON")
        XCTAssertThrowsError(try Update.release(response: response(403), data: Data())) { error in
            XCTAssertEqual(error as? Update.HTTPStatus, Update.HTTPStatus(code: 403))
            XCTAssertEqual(Update.reason(error), "HTTP 403")
        }
        XCTAssertThrowsError(try Update.release(response: response(500), data: data))
        XCTAssertThrowsError(try Update.release(response: URLResponse(), data: data), "not HTTP")
    }

    func testReasons() {
        XCTAssertEqual(Update.reason(URLError(.timedOut)), "timeout")
        XCTAssertEqual(Update.reason(URLError(.notConnectedToInternet)), "offline")
        XCTAssertEqual(Update.reason(URLError(.cannotFindHost)), "DNS")
        XCTAssertEqual(Update.reason(URLError(.secureConnectionFailed)), "URLError -1200")
        XCTAssertEqual(Update.reason(CocoaError(.fileNoSuchFile)), "error")
    }

    /// Nothing but what GitHub needs: no version, no Mac, no usage.
    func testRequest() {
        let request = Update.request
        XCTAssertEqual(request.url?.absoluteString, "https://api.github.com/repos/afy0817/GodseonDongle/releases/latest")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.allHTTPHeaderFields,
                       ["Accept": "application/vnd.github+json", "User-Agent": "GodseonDongle", "Accept-Language": "en"],
                       "no version in the user agent, not the Mac's languages")
        XCTAssertEqual(request.timeoutInterval, 15)
        XCTAssertEqual(request.cachePolicy, .reloadIgnoringLocalCacheData)
    }

    func testDownload() {
        XCTAssertEqual(Update.downloadURL(release).absoluteString,
                       "https://github.com/afy0817/GodseonDongle/releases/download/v0.3.3/GodseonDongle-0.3.3.dmg")
        let zipOnly = Update.release(json: changed("assets", [asset("GodseonDongle-0.3.3.zip"), asset("vm_assets-sources.tar.gz")]))!
        XCTAssertEqual(Update.downloadURL(zipOnly), zipOnly.page, "only dmg is matched, not zip")
        let sourceOnly = Update.release(json: changed("assets", [asset("vm_assets-sources.tar.gz")]))!
        XCTAssertEqual(Update.downloadURL(sourceOnly), sourceOnly.page, "no app DMG: the release page")
        let none = Update.release(json: changed("assets", []))!
        XCTAssertEqual(Update.downloadURL(none), none.page)
        for url in [Update.downloadURL(release), release.page] {
            XCTAssertNotNil(Update.gitHubURL(url.absoluteString), "only github.com opens")
        }
        XCTAssertNil(Update.gitHubURL("https://github.com.evil.example/x"))
        XCTAssertNil(Update.gitHubURL("file:///Applications"))
        XCTAssertNil(Update.gitHubURL(nil))
    }

    func testDotAndNotice() {
        let done = Update.Check.done(release, at: Date())
        XCTAssertEqual(Update.pending(done, current: "0.3.2", skipped: nil), release)
        XCTAssertNil(Update.pending(done, current: "0.3.2", skipped: "0.3.3"), "skipped")
        XCTAssertEqual(Update.pending(done, current: "0.3.2", skipped: "0.3.2"), release, "an older skip does not hide a newer one")
        XCTAssertNil(Update.pending(done, current: "0.3.3", skipped: nil), "up to date")
        XCTAssertNil(Update.pending(done, current: "0.4.0", skipped: nil), "a build ahead of the release")
        XCTAssertNil(Update.pending(done, current: "?", skipped: nil))
        XCTAssertNil(Update.pending(.done(nil, at: Date()), current: "0.3.2", skipped: nil))
        XCTAssertNil(Update.pending(.idle, current: "0.3.2", skipped: nil))
        XCTAssertNil(Update.pending(.checking, current: "0.3.2", skipped: nil))
        XCTAssertNil(Update.pending(.failed("HTTP 403", at: Date()), current: "0.3.2", skipped: nil))
    }

    func testSettingsLines() throws {
        let seoul = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let at = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-30T00:05:00Z"))
        XCTAssertEqual(Update.clock(at, timeZone: seoul), "09:05")

        func line(_ check: Update.Check, _ current: String = "0.3.2", skipped: String? = nil, auto: Bool = true) -> Update.Line {
            Update.line(check, current: current, skipped: skipped, auto: auto)
        }
        XCTAssertEqual(line(.idle, auto: false), Update.Line(tone: .muted, title: "GodseonDongle 0.3.2",
                                                              detail: "켤 때 확인이 꺼져 있어요. ‘지금 확인’을 누르면 확인해요."))
        XCTAssertEqual(line(.idle).detail, "새 버전을 확인하는 중…")
        XCTAssertEqual(line(.checking), Update.Line(tone: .busy, title: "GodseonDongle 0.3.2", detail: "새 버전을 확인하는 중…"))
        XCTAssertEqual(line(.failed("HTTP 403", at: at)),
                       Update.Line(tone: .bad, title: "GodseonDongle 0.3.2",
                                   detail: "확인하지 못했어요 (HTTP 403). 인터넷 연결을 확인하고 다시 해 보세요."))
        XCTAssertEqual(line(.done(release, at: at), "0.3.3"),
                       Update.Line(tone: .ok, title: "GodseonDongle 0.3.3 · 최신 버전이에요",
                                   detail: "\(Update.clock(at))에 GitHub 릴리스에서 확인했어요"))
        XCTAssertEqual(line(.done(nil, at: at)).tone, .ok, "no release yet: nothing newer")
        XCTAssertEqual(line(.done(release, at: at)),
                       Update.Line(tone: .new, title: "새 버전 0.3.3", detail: "지금 쓰는 버전 0.3.2 · 2026-11-27 공개",
                                   release: release, skipped: false))
        XCTAssertEqual(line(.done(release, at: at), skipped: "0.3.3"),
                       Update.Line(tone: .muted, title: "새 버전 0.3.3",
                                   detail: "지금 쓰는 버전 0.3.2 · 2026-11-27 공개 · 건너뛴 버전이라 알림을 띄우지 않아요",
                                   release: release, skipped: true))
        let undated = Update.release(json: changed("published_at", nil))!
        XCTAssertEqual(line(.done(undated, at: at)).detail, "지금 쓰는 버전 0.3.2")
        XCTAssertEqual(line(.done(release, at: at), "?"),
                       Update.Line(tone: .muted, title: "GodseonDongle ?", detail: "버전이 없는 빌드라 새 버전을 확인하지 않아요."))
    }

    private func scratchDefaults() throws -> UserDefaults {
        let suite = "GodseonDongleTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    func testChoicesAreSaved() throws {
        let defaults = try scratchDefaults()
        defaults.set("KR", forKey: "Country")
        XCTAssertEqual(UpdateSettings.load(from: defaults), UpdateSettings(auto: true, skipped: nil), "the first time")

        UpdateSettings.setAuto(false, in: defaults)
        UpdateSettings.setSkipped(" 0.3.3 ", in: defaults)
        XCTAssertEqual(defaults.object(forKey: "UpdateCheck") as? Bool, false)
        XCTAssertEqual(defaults.string(forKey: "SkippedUpdate"), "0.3.3")
        XCTAssertEqual(UpdateSettings.load(from: defaults), UpdateSettings(auto: false, skipped: "0.3.3"))

        UpdateSettings.setAuto(true, in: defaults)
        UpdateSettings.setSkipped(nil, in: defaults)
        XCTAssertNil(defaults.object(forKey: "UpdateCheck"), "the default leaves no key")
        XCTAssertNil(defaults.object(forKey: "SkippedUpdate"))
        XCTAssertEqual(defaults.string(forKey: "Country"), "KR", "other settings stay")

        UpdateSettings.setSkipped("  ", in: defaults)
        XCTAssertNil(defaults.object(forKey: "SkippedUpdate"), "blank is none")
        defaults.set(" ", forKey: "SkippedUpdate")
        XCTAssertNil(UpdateSettings.load(from: defaults).skipped)
    }

    @MainActor
    func testUpdaterChoices() throws {
        let defaults = try scratchDefaults()
        let updater = Updater(current: "0.3.2", defaults: defaults)
        XCTAssertTrue(updater.canCheck)
        XCTAssertNil(updater.pending, "nothing checked yet")
        updater.noticeOpen = true
        updater.skip("0.3.3")
        XCTAssertEqual(updater.settings.skipped, "0.3.3")
        XCTAssertFalse(updater.noticeOpen, "skipping closes the notice")
        updater.skip(nil)
        XCTAssertNil(defaults.object(forKey: "SkippedUpdate"))
        updater.setAuto(false)
        XCTAssertEqual(Updater(current: "0.3.2", defaults: defaults).settings.auto, false, "kept for the next launch")
        XCTAssertFalse(Updater(current: "?", defaults: defaults).canCheck)
    }
}
