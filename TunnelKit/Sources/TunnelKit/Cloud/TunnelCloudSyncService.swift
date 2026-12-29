import Foundation
import SwiftData

@MainActor
public final class TunnelCloudSyncService {
    public static let shared = TunnelCloudSyncService()

    private let supabase: TunnelSupabaseClient

    public init(supabase: TunnelSupabaseClient = .shared) {
        self.supabase = supabase
    }

    public func pushSession(
        _ record: TunnelSessionRecord,
        session: TunnelAuthSession?
    ) async {
        guard let session,
              session.mode == .supabase,
              await supabase.isConfigured() else {
            return
        }

        let dto = TunnelSessionSyncDTO(
            id: record.id,
            user_id: session.userID,
            platform: record.platformRaw,
            declared_intent: record.declaredIntent,
            planned_duration_seconds: record.plannedDurationSeconds,
            elapsed_seconds: record.elapsedSeconds,
            drift_warnings_count: record.driftWarningsCount,
            strict_mode_enabled: record.strictModeEnabled,
            started_at: record.startedAt,
            ended_at: record.endedAt
        )
        try? await supabase.upsertSession(dto, accessToken: session.accessToken)
    }

    public func pushNote(
        _ note: TunnelStudyNote,
        session: TunnelAuthSession?
    ) async {
        guard let session,
              session.mode == .supabase,
              await supabase.isConfigured() else {
            return
        }

        let dto = TunnelStudyNoteSyncDTO(
            id: note.id,
            user_id: session.userID,
            session_id: note.sessionID,
            source_title: note.sourceTitle,
            source_url: note.sourceURLString,
            takeaways_markdown: note.takeawaysMarkdown,
            flashcards_json: note.flashcardsJSON,
            created_at: note.createdAt
        )
        try? await supabase.upsertNote(dto, accessToken: session.accessToken)
    }

    /// Pulls remote sessions and study notes into local SwiftData, deduplicating by UUID.
    public func pullFromCloud(
        into modelContext: ModelContext,
        session: TunnelAuthSession?
    ) async -> Int {
        guard let session,
              session.mode == .supabase,
              await supabase.isConfigured() else {
            return 0
        }

        var mergedCount = 0

        if let remoteSessions = try? await supabase.fetchSessions(accessToken: session.accessToken) {
            let localSessions = (try? modelContext.fetch(FetchDescriptor<TunnelSessionRecord>())) ?? []
            let existingIDs = Set(localSessions.map(\.id))

            for remote in remoteSessions where !existingIDs.contains(remote.id) {
                let record = TunnelSessionRecord(
                    id: remote.id,
                    platform: TunnelPlatform(rawValue: remote.platform) ?? .youtube,
                    declaredIntent: remote.declared_intent,
                    plannedDurationSeconds: remote.planned_duration_seconds,
                    elapsedSeconds: remote.elapsed_seconds,
                    driftWarningsCount: remote.drift_warnings_count,
                    startedAt: remote.started_at,
                    endedAt: remote.ended_at,
                    strictModeEnabled: remote.strict_mode_enabled
                )
                modelContext.insert(record)
                mergedCount += 1
            }
        }

        if let remoteNotes = try? await supabase.fetchNotes(accessToken: session.accessToken) {
            let localNotes = (try? modelContext.fetch(FetchDescriptor<TunnelStudyNote>())) ?? []
            let existingNoteIDs = Set(localNotes.map(\.id))

            for remote in remoteNotes where !existingNoteIDs.contains(remote.id) {
                let note = TunnelStudyNote(
                    id: remote.id,
                    sessionID: remote.session_id,
                    sourceTitle: remote.source_title,
                    sourceURLString: remote.source_url,
                    takeawaysMarkdown: remote.takeaways_markdown,
                    flashcardsJSON: remote.flashcards_json,
                    createdAt: remote.created_at
                )
                modelContext.insert(note)
                mergedCount += 1
            }
        }

        if mergedCount > 0 {
            try? modelContext.save()
        }
        return mergedCount
    }
}
