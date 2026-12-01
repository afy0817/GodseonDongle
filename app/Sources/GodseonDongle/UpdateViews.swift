// SPDX-FileCopyrightText: 2026 GodSeon
// SPDX-License-Identifier: MIT

import SwiftUI

/// Under the window's content when the check at launch found a newer release (Update.swift).
struct UpdateBanner: View {
    @ObservedObject var updater: Updater

    var body: some View {
        if updater.noticeOpen, let release = updater.pending {
            HStack(spacing: 10) {
                Image(systemName: "arrow.down.circle.fill").foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t("새 버전 GodseonDongle \(release.version)")).font(.callout.weight(.semibold))
                    Text(t("받기는 앱 DMG를 기본 브라우저로 받아요. 앱을 바꾸는 법은 설정의 ‘앱 업데이트’에 있어요."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(t("이 버전 건너뛰기")) { updater.skip(release.version) }
                Button(t("릴리스 노트")) { updater.open(release.page) }
                Button(t("받기")) { updater.open(Update.downloadURL(release)) }
                    .buttonStyle(.borderedProminent)
                Button {
                    updater.noticeOpen = false
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .help(t("닫기"))
            }
            .controlSize(.small)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.quaternary.opacity(0.5))
        }
    }
}

/// Settings' 앱 업데이트 section: this build, the last check, 받기 · 릴리스 노트 · 지금 확인 and the
/// two choices. 켤 때 새 버전 확인 and 이 버전 건너뛰기 are saved at once, like the language.
struct UpdateSection: View {
    @ObservedObject var updater: Updater

    /// Settings scrolls here when it opens while a new version waits.
    static let scrollID = "updates"

    var body: some View {
        let line = updater.line
        Section {
            HStack(spacing: 10) {
                Image(systemName: symbol(line.tone))
                    .foregroundStyle(color(line.tone))
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(line.title)
                    Text(line.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Spacer()
                if line.tone == .busy { ProgressView().controlSize(.small) }
            }
            .id(Self.scrollID)
            HStack {
                if let release = line.release {
                    Button(t("받기")) { updater.open(Update.downloadURL(release)) }
                        .buttonStyle(.borderedProminent)
                    Button(t("릴리스 노트")) { updater.open(release.page) }
                    Button(line.skipped ? t("건너뛰기 취소") : t("이 버전 건너뛰기")) {
                        updater.skip(line.skipped ? nil : release.version)
                    }
                }
                Spacer()
                Button(t("지금 확인")) { updater.checkNow() }
                    .disabled(!updater.canCheck || updater.check == .checking)
            }
            if line.release != nil {
                Text(t("받기는 앱 DMG를 기본 브라우저로 받아요. 먼저 이 앱을 종료하고(동글과 폰을 macOS에 돌려줘요) DMG를 열어 GodseonDongle.app을 Applications로 끌어 놓아요. ad-hoc 서명에 공증이 없어서 처음 열 때 macOS가 막으면 시스템 설정 > 개인정보 보호 및 보안에서 ‘그래도 열기’를 눌러요. 도우미가 바뀐 버전이면 설정에 ‘도우미 업데이트’가 보여요(관리자 암호). 저장된 Wi-Fi에 붙을 때 키체인 허용을 한 번 더 물을 수 있어요."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Toggle(t("켤 때 새 버전 확인"), isOn: Binding(get: { updater.settings.auto }, set: { updater.setAuto($0) }))
            Text(t("앱을 켤 때 GitHub에 최신 릴리스 정보를 한 번 물어요. 앱 버전이나 사용 정보는 보내지 않아요."))
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text(t("앱 업데이트"))
        }
    }

    private func symbol(_ tone: Update.Tone) -> String {
        switch tone {
        case .ok: return "checkmark.circle.fill"
        case .new: return "arrow.down.circle.fill"
        case .busy: return "arrow.triangle.2.circlepath"
        case .muted: return "circle.dashed"
        case .bad: return "exclamationmark.triangle.fill"
        }
    }

    private func color(_ tone: Update.Tone) -> Color {
        switch tone {
        case .ok: return .green
        case .new: return .accentColor
        case .busy, .muted: return .secondary
        case .bad: return .orange
        }
    }
}
