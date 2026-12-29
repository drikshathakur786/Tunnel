import Combine
import Foundation
import SwiftData
import TunnelKit

enum TunnelAlignmentBadge: Equatable {
    case aligned
    case checking
    case drifted
}

@MainActor
final class TunnelSessionViewModel: ObservableObject {
    @Published var selectedPlatform: TunnelPlatform = .youtube
    @Published var declaredIntent: String = ""
    @Published var durationPreset: TunnelDurationPreset = .twentyFiveMinutes
    @Published var strictModeEnabled: Bool = false

    @Published private(set) var activeSession: TunnelSessionRecord?
    @Published private(set) var activeTargetURL: URL?
    @Published private(set) var remainingSeconds: Int = 0
    @Published private(set) var blockedCount: Int = 0
    @Published private(set) var lastBlockedReason: String?

    // Drift & AI Gate Telemetry
    @Published var activeBlockedOverlayReason: String?
    @Published private(set) var blockedURLPath: String = ""
    @Published private(set) var blockedItemTitle: String = ""
    @Published private(set) var blockedExplanation: String = ""
    @Published private(set) var alignmentBadge: TunnelAlignmentBadge = .aligned

    @Published private(set) var currentPageTitle: String = ""
    @Published private(set) var currentPageHost: String = ""
    @Published var isBrowserPresented: Bool = false

    // Strict Mode Buddy Key Unlock State
    @Published var isStrictUnlockPresented: Bool = false
    @Published private(set) var activeBuddyRequest: TunnelBuddyKeyRequestDTO?
    @Published var buddyCodeInput: String = ""
    @Published var strictUnlockError: String?
    @Published private(set) var isRequestingBuddyKey: Bool = false

    private var timerTask: Task<Void, Never>?
    private var clearBannerTask: Task<Void, Never>?
    private var classificationTask: Task<Void, Never>?
    private var sessionStartDate: Date?
    private var lastClassifiedKey: String = ""
    private var lastAlignedContentTitle: String = ""
    private var lastAlignedContentURL: String = ""

    private let classifier: IntentClassifierService

    init(classifier: IntentClassifierService = .shared) {
        self.classifier = classifier
    }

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
            plannedDurationSeconds: durationPreset.seconds,
            strictModeEnabled: strictModeEnabled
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
        blockedItemTitle = ""
        blockedExplanation = ""
        alignmentBadge = .aligned
        currentPageTitle = selectedPlatform.displayName
        currentPageHost = targetURL.host ?? selectedPlatform.displayName
        sessionStartDate = Date()
        lastClassifiedKey = ""
        lastAlignedContentTitle = ""
        lastAlignedContentURL = ""
        isBrowserPresented = true
        isStrictUnlockPresented = false
        activeBuddyRequest = nil
        buddyCodeInput = ""
        strictUnlockError = nil

        TunnelLiveActivityCoordinator.shared.start(
            platformName: selectedPlatform.displayName,
            declaredIntent: trimmedIntent,
            durationSeconds: durationPreset.seconds,
            currentHost: currentPageHost
        )
        syncSharedSessionSnapshot(isActive: true)

        startCountdown(in: modelContext)
    }

    func applyHandoff(_ request: TunnelHandoffRequest, in modelContext: ModelContext) {
        selectedPlatform = request.platform
        durationPreset = request.durationPreset
        if !request.intent.isEmpty {
            declaredIntent = request.intent
            startSession(in: modelContext)
        }
    }

    func recordBlockedNavigation(
        reason: String,
        blockedPath: String = "",
        blockedTitle: String = "",
        explanation: String = ""
    ) {
        blockedCount += 1
        lastBlockedReason = reason
        activeBlockedOverlayReason = reason
        if !blockedPath.isEmpty {
            blockedURLPath = blockedPath
        }
        blockedItemTitle = blockedTitle
        blockedExplanation = explanation.isEmpty
            ? "Algorithmic feeds sit outside your declared session window. Your focus timer is still active."
            : explanation
        alignmentBadge = .drifted
        activeSession?.driftWarningsCount = blockedCount
        syncLiveActivityAndSharedState()

        clearBannerTask?.cancel()
        clearBannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled else { return }
            self?.lastBlockedReason = nil
        }
    }

    func dismissBlockedOverlay() {
        activeBlockedOverlayReason = nil
        alignmentBadge = .aligned
        syncLiveActivityAndSharedState()
    }

    func updatePageTelemetry(urlString: String, title: String) {
        if let url = URL(string: urlString), let host = url.host, !host.isEmpty {
            currentPageHost = host
        }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTitle.isEmpty {
            currentPageTitle = cleanTitle
        }

        guard IntentClassifierService.shouldEvaluateContent(urlString: urlString, title: cleanTitle) else {
            return
        }

        let key = "\(urlString)|\(cleanTitle)"
        guard key != lastClassifiedKey else { return }
        lastClassifiedKey = key

        classificationTask?.cancel()
        alignmentBadge = .checking

        let request = IntentClassificationRequest(
            declaredIntent: trimmedIntent,
            pageURL: urlString,
            pageTitle: cleanTitle
        )

        let classifier = self.classifier
        classificationTask = Task { [weak self] in
            let result = await classifier.classify(request)
            guard let self, !Task.isCancelled else { return }

            if !result.isAligned && result.confidence >= 0.65 {
                let path = URL(string: urlString).map { "\($0.host ?? "")\($0.path)" } ?? urlString
                self.recordBlockedNavigation(
                    reason: "Drift detected",
                    blockedPath: path,
                    blockedTitle: cleanTitle,
                    explanation: result.shortReason
                )
            } else {
                self.alignmentBadge = .aligned
                self.lastAlignedContentTitle = cleanTitle
                self.lastAlignedContentURL = urlString
            }
            self.syncLiveActivityAndSharedState()
        }
    }

    func attemptEndSession(in modelContext: ModelContext) {
        if strictModeEnabled && remainingSeconds > 0 {
            strictUnlockError = nil
            isStrictUnlockPresented = true
        } else {
            endSession(in: modelContext)
        }
    }

    func requestBuddyUnlockKey(buddyEmail: String, authSession: TunnelAuthSession?) async {
        strictUnlockError = nil
        isRequestingBuddyKey = true
        defer { isRequestingBuddyKey = false }

        do {
            let created = try await TunnelBuddyKeyService.shared.requestUnlockCode(
                session: authSession,
                buddyEmail: buddyEmail,
                reason: "Early unlock during '\(trimmedIntent)'"
            )
            activeBuddyRequest = created
        } catch {
            strictUnlockError = error.localizedDescription
        }
    }

    func verifyBuddyCodeAndEndSession(authSession: TunnelAuthSession?, in modelContext: ModelContext) async {
        strictUnlockError = nil
        guard let request = activeBuddyRequest else {
            strictUnlockError = "Send a Buddy Key request first."
            return
        }

        do {
            let verified = try await TunnelBuddyKeyService.shared.verifyUnlockCode(
                requestID: request.id,
                enteredCode: buddyCodeInput,
                session: authSession
            )
            if verified {
                isStrictUnlockPresented = false
                endSession(in: modelContext)
            }
        } catch {
            strictUnlockError = error.localizedDescription
        }
    }

    func endSession(in modelContext: ModelContext) {
        timerTask?.cancel()
        timerTask = nil
        clearBannerTask?.cancel()
        clearBannerTask = nil
        classificationTask?.cancel()
        classificationTask = nil

        let sessionSnapshot = activeSession
        let capturedIntent = trimmedIntent
        let capturedPlatform = selectedPlatform
        let capturedTitle = lastAlignedContentTitle.isEmpty ? currentPageTitle : lastAlignedContentTitle
        let capturedURL = lastAlignedContentURL.isEmpty ? (activeTargetURL?.absoluteString ?? "") : lastAlignedContentURL

        if let record = sessionSnapshot {
            let elapsed = sessionStartDate.map { max(1, Int(Date().timeIntervalSince($0))) } ?? (record.plannedDurationSeconds - remainingSeconds)
            record.elapsedSeconds = elapsed
            record.driftWarningsCount = blockedCount
            record.endedAt = Date()
            try? modelContext.save()

            Task {
                let authSession = await TunnelAuthService.shared.currentSession()
                await TunnelCloudSyncService.shared.pushSession(record, session: authSession)
            }

            // Persist study note when purposeful content was viewed or session ran >= 15s
            if !lastAlignedContentTitle.isEmpty || elapsed >= 15 {
                Task {
                    let payload = await TranscriptNotesService.shared.generateStudyNotePayload(
                        sessionID: record.id,
                        declaredIntent: capturedIntent,
                        visitedTitle: capturedTitle,
                        visitedURL: capturedURL,
                        platform: capturedPlatform
                    )
                    let note = TunnelStudyNote(
                        sessionID: payload.sessionID,
                        sourceTitle: payload.sourceTitle,
                        sourceURLString: payload.sourceURLString,
                        takeawaysMarkdown: payload.takeawaysMarkdown,
                        flashcardsJSON: payload.flashcardsJSON
                    )
                    modelContext.insert(note)
                    try? modelContext.save()

                    let authSession = await TunnelAuthService.shared.currentSession()
                    await TunnelCloudSyncService.shared.pushNote(note, session: authSession)
                }
            }
        }

        TunnelLiveActivityCoordinator.shared.end(blockedCount: blockedCount, currentHost: currentPageHost)
        TunnelSharedState.clearActiveSession()

        isBrowserPresented = false
        activeBlockedOverlayReason = nil
        activeSession = nil
        activeTargetURL = nil
        sessionStartDate = nil
    }

    private func syncLiveActivityAndSharedState() {
        let stateToken: String
        switch alignmentBadge {
        case .aligned: stateToken = "aligned"
        case .checking: stateToken = "checking"
        case .drifted: stateToken = "drifted"
        }

        TunnelLiveActivityCoordinator.shared.update(
            remainingSeconds: remainingSeconds,
            blockedCount: blockedCount,
            alignmentState: stateToken,
            currentHost: currentPageHost
        )
        syncSharedSessionSnapshot(isActive: activeSession != nil)
    }

    private func syncSharedSessionSnapshot(isActive: Bool) {
        let start = sessionStartDate ?? Date()
        let planned = activeSession?.plannedDurationSeconds ?? durationPreset.seconds
        let snapshot = TunnelActiveSessionSnapshot(
            platformRawValue: selectedPlatform.rawValue,
            declaredIntent: trimmedIntent,
            startedAt: start,
            targetEndDate: start.addingTimeInterval(TimeInterval(planned)),
            blockedCount: blockedCount,
            isActive: isActive
        )
        TunnelSharedState.saveActiveSession(snapshot)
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
