import SwiftData
import SwiftUI
import TunnelKit

struct NotesPlaceholderView: View {
    @Query(sort: \TunnelStudyNote.createdAt, order: .reverse)
    private var notes: [TunnelStudyNote]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    if notes.isEmpty {
                        emptyInstrumentState
                    } else {
                        ForEach(notes) { note in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(note.sourceTitle)
                                    .font(TunnelTypography.bodyMedium)
                                    .foregroundStyle(TunnelTheme.inkPrimary)
                                Text(note.takeawaysMarkdown)
                                    .font(TunnelTypography.body)
                                    .foregroundStyle(TunnelTheme.inkSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .tunnelHairlineCard()
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
            .background(TunnelTheme.canvas.ignoresSafeArea())
            .navigationTitle("Notes")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var emptyInstrumentState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NO EXTRACTED TAKEAWAYS")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.1)
                .foregroundStyle(TunnelTheme.inkTertiary)

            Text("Knowledge Retention Vault")
                .font(.headline)
                .foregroundStyle(TunnelTheme.inkPrimary)

            Text("Structured takeaways and recall cards from your focused Tunnel sessions will appear here automatically.")
                .font(TunnelTypography.body)
                .foregroundStyle(TunnelTheme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .tunnelHairlineCard()
    }
}
