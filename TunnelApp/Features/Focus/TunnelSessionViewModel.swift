import Combine
import Foundation
import SwiftData
import TunnelKit

@MainActor
final class TunnelSessionViewModel: ObservableObject {
    @Published var selectedPlatform: TunnelPlatform = .youtube
    @Published var declaredIntent: String = ""
    @Published var durationPreset: TunnelDurationPreset = .twentyFiveMinutes

    @Published private(set) var activeSession: TunnelSessionRecord?
    @Published private(set) var activeTargetURL: URL?
    @Published private(set) var remainingSeconds: Int = 0
    @Published private(set) var blockedCount: Int = 0
    @Published private(set) var lastBlockedReason: String?
    @Published var activeBlockedOverlayReason: String?
    @Published private(set) var blockedURLPath: String = ""
    @Published private(set) var currentPageTitle: String = ""
    @Published private(set) var currentPageHost: String = ""
    @Published var isBrowserPresented: Bool = false

    private var timerTask: Task<Void, Never>?
    private var clearBannerTask: Task<Void, Never>?
    private var sessionStartDate: Date?

    var trimmedIntent: String {
        declaredIntent.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canStartSession: Bool {
        !trimmedIntent.isEmpty
    }

    func startSession(in modelContext: ModelContext) {
        guard canStartSession else { return }

        let targetURL = TunnelWebRules.entryURL(for: selectedPlatform, intent: trimmedIntent)
        let record = TunnelSessionRecord(
            platform: selectedPlatform,
            declaredIntent: trimmedIntent,
            plannedDurationSeconds: durationPreset.seconds
        )
        modelContext.insert(record)
        try? modelContext.save()

        activeSession = record
        activeTargetURL = targetURL
        remainingSeconds = durationPreset.seconds
        blockedCount = 0
        lastBlockedReason = nil
        activeBlockedOverlayReason = nil
        blockedURLPath = ""
        currentPageTitle = selectedPlatform.displayName
        currentPageHost = targetURL.host ?? selectedPlatform.displayName
        sessionStartDate = Date()
        isBrowserPresented = true

        startCountdown(in: modelContext)
    }

    func recordBlockedNavigation(reason: String, blockedPath: String = "") {
        blockedCount += 1
        lastBlockedReason = reason
        activeBlockedOverlayReason = reason
        if !blockedPath.isEmpty {
            blockedURLPath = blockedPath
        }
        activeSession?.driftWarningsCount = blockedCount

        clearBannerTask?.cancel()
        clearBannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled else { return }
            self?.lastBlockedReason = nil
        }
    }

    func dismissBlockedOverlay() {
        activeBlockedOverlayReason = nil
    }

    func updatePageTelemetry(urlString: String, title: String) {
        if let url = URL(string: urlString), let host = url.host, !host.isEmpty {
            currentPageHost = host
        }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTitle.isEmpty {
            currentPageTitle = cleanTitle
        }
    }

    func endSession(in modelContext: ModelContext) {
        timerTask?.cancel()
        timerTask = nil
        clearBannerTask?.cancel()
        clearBannerTask = nil

        if let record = activeSession {
            let elapsed = sessionStartDate.map { max(1, Int(Date().timeIntervalSince($0))) } ?? (record.plannedDurationSeconds - remainingSeconds)
            record.elapsedSeconds = elapsed
            record.driftWarningsCount = blockedCount
            record.endedAt = Date()
            try? modelContext.save()
        }

        isBrowserPresented = false
        activeBlockedOverlayReason = nil
        activeSession = nil
        activeTargetURL = nil
        sessionStartDate = nil
    }

    private func startCountdown(in modelContext: ModelContext) {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { break }

                if self.remainingSeconds > 0 {
                    self.remainingSeconds -= 1
                } else {
                    self.endSession(in: modelContext)
                    break
                }
            }
        }
    }
}
