import SwiftData
import SwiftUI
import TunnelKit

struct NotesView: View {
    @Query(sort: \TunnelStudyNote.createdAt, order: .reverse)
    private var notes: [TunnelStudyNote]

    @State private var expandedCardIDs: Set<UUID> = []

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                headerRow

                if notes.isEmpty {
                    emptyInstrumentState
                } else {
                    ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                        noteCard(note, index: index + 1)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 104)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
    }

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Notes")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Spacer()

            Text("TNL / 04  •  \(notes.count) NOTES")
                .font(TunnelTypography.telemetryMeta)
                .monospacedDigit()
                .tracking(0.8)
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    private func noteCard(_ note: TunnelStudyNote, index: Int) -> some View {
        let bulletLines = note.takeawaysMarkdown
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .map { line -> String in
                if line.hasPrefix("- ") { return String(line.dropFirst(2)) }
                if line.hasPrefix("• ") { return String(line.dropFirst(2)) }
                return line
            }
            .filter { !$0.isEmpty }

        let flashcards = TranscriptNotesService.decodeFlashcards(from: note.flashcardsJSON)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("NOTE / \(String(format: "%02d", index))")
                    .font(TunnelTypography.telemetryMeta)
                    .foregroundStyle(TunnelTheme.inkTertiary)
                Spacer()
                Text(note.createdAt, style: .time)
                    .font(TunnelTypography.telemetryMeta)
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }

            if !note.sourceURLString.isEmpty {
                Text(note.sourceURLString.uppercased())
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(TunnelTheme.inkTertiary)
                    .lineLimit(1)
            }

            Text(note.sourceTitle)
                .font(.headline.weight(.semibold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Divider().overlay(TunnelTheme.hairline)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(bulletLines.enumerated()), id: \.offset) { idx, line in
                    HStack(alignment: .top, spacing: 10) {
                        Text(String(format: "%02d", idx + 1))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(TunnelTheme.signal)
                            .padding(.top, 2)

                        Text(line)
                            .font(TunnelTypography.body)
                            .foregroundStyle(TunnelTheme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if !flashcards.isEmpty {
                Divider().overlay(TunnelTheme.hairline)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(flashcards) { card in
                        let isExpanded = expandedCardIDs.contains(card.id)
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.88)) {
                                if isExpanded {
                                    expandedCardIDs.remove(card.id)
                                } else {
                                    expandedCardIDs.insert(card.id)
                                }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Image(systemName: "rectangle.stack")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text("Q: \(card.question)")
                                        .font(.caption.weight(.medium))
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                        .font(.system(size: 10, weight: .semibold))
                                }
                                .foregroundStyle(isExpanded ? TunnelTheme.signal : TunnelTheme.inkPrimary)

                                if isExpanded {
                                    Text(card.answer)
                                        .font(.caption)
                                        .foregroundStyle(TunnelTheme.inkSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(isExpanded ? TunnelTheme.signal.opacity(0.08) : TunnelTheme.surfaceRecessed)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(isExpanded ? TunnelTheme.signal.opacity(0.75) : TunnelTheme.hairline, lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .tunnelHairlineCard()
    }

    private var emptyInstrumentState: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("SESSION NOTEBOOK")
                    .font(TunnelTypography.telemetryMeta)
                    .tracking(1.0)
                    .foregroundStyle(TunnelTheme.inkTertiary)
                Spacer()
                Text("00 ENTRIES")
                    .font(TunnelTypography.telemetryMeta)
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }

            Text("Zero retained takeaways yet.")
                .font(.title3.weight(.semibold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Text("Complete a study video in Tunnel Mode and structured 3-bullet takeaways and recall cards will save here automatically.")
                .font(TunnelTypography.body)
                .foregroundStyle(TunnelTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                Circle()
                    .fill(TunnelTheme.aligned)
                    .frame(width: 6, height: 6)
                Text("LOCAL SWIFTDATA VAULT · STANDBY")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .tunnelHairlineCard()
    }
}
