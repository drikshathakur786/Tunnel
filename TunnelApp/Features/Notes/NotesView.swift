import SwiftData
import SwiftUI
import TunnelKit

struct NotesView: View {
    @Query(sort: \TunnelStudyNote.createdAt, order: .reverse)
    private var notes: [TunnelStudyNote]

    @State private var expandedNoteID: UUID?
    @State private var flippedCardIDs: Set<UUID> = []

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                headerRow
                    .padding(.bottom, 4)

                if notes.isEmpty {
                    emptyCard
                } else {
                    ForEach(notes) { note in
                        noteCard(note)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 104)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
        .onAppear {
            if expandedNoteID == nil {
                expandedNoteID = notes.first?.id
            }
        }
        .onChange(of: notes.count) { _, _ in
            if expandedNoteID == nil {
                expandedNoteID = notes.first?.id
            }
        }
    }

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Notes")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Spacer()

            Text("\(notes.count)")
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    private func noteCard(_ note: TunnelStudyNote) -> some View {
        let isExpanded = expandedNoteID == note.id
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
        let hostLabel = URL(string: note.sourceURLString)?.host?.uppercased() ?? "TUNNEL"

        return VStack(alignment: .leading, spacing: 14) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    expandedNoteID = isExpanded ? nil : note.id
                }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        if isExpanded {
                            Text(hostLabel)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .tracking(0.8)
                                .foregroundStyle(TunnelTheme.inkTertiary)
                        }

                        Text(note.sourceTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(TunnelTheme.inkPrimary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(isExpanded ? 2 : 1)

                        if !isExpanded {
                            Text("\(bulletLines.count) TAKEAWAYS")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .tracking(0.7)
                                .foregroundStyle(TunnelTheme.inkTertiary)
                        }
                    }

                    Spacer()

                    if !isExpanded {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(TunnelTheme.inkTertiary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(bulletLines.prefix(3).enumerated()), id: \.offset) { idx, line in
                        HStack(alignment: .top, spacing: 10) {
                            Text(String(format: "%02d", idx + 1))
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(TunnelTheme.signal)

                            Text(line)
                                .font(.caption)
                                .foregroundStyle(TunnelTheme.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                if let card = flashcards.first {
                    Divider()
                        .overlay(TunnelTheme.hairline)

                    let isFlipped = flippedCardIDs.contains(card.id)
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            if isFlipped {
                                flippedCardIDs.remove(card.id)
                            } else {
                                flippedCardIDs.insert(card.id)
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isFlipped ? "checkmark.circle" : "rectangle.on.rectangle")
                                .font(.system(size: 11, weight: .semibold))
                            Text(isFlipped ? "A: \(card.answer)" : "Q: \(card.question)")
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .lineLimit(isFlipped ? 3 : 1)
                                .multilineTextAlignment(.leading)
                        }
                        .foregroundStyle(TunnelTheme.signal)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(TunnelTheme.signalTint.opacity(0.45))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(TunnelTheme.signal.opacity(0.55), lineWidth: 0.85)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("VAULT EMPTY")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .tracking(0.9)
                .foregroundStyle(TunnelTheme.inkTertiary)

            Text("Complete a focus session to save 3 crisp takeaways and recall flashcards here.")
                .font(TunnelTypography.body)
                .foregroundStyle(TunnelTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
    }
}
