import Foundation

public struct TunnelFlashcard: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let question: String
    public let answer: String

    public init(id: UUID = UUID(), question: String, answer: String) {
        self.id = id
        self.question = question
        self.answer = answer
    }
}

public struct GeneratedStudyNotePayload: Codable, Equatable, Sendable {
    public let sessionID: UUID
    public let sourceTitle: String
    public let sourceURLString: String
    public let takeawaysMarkdown: String
    public let flashcards: [TunnelFlashcard]

    public var flashcardsJSON: String {
        let data = (try? JSONEncoder().encode(flashcards)) ?? Data()
        return String(data: data, encoding: .utf8) ?? "[]"
    }
}

public actor TranscriptNotesService {
    public static let shared = TranscriptNotesService()

    private let urlSession: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        self.urlSession = URLSession(configuration: config)
    }

    /// Generates 3 concise takeaways and 2 active-recall flashcards for a completed session.
    /// Uses configured LLM when available, or builds clean structured takeaways offline.
    public func generateStudyNotePayload(
        sessionID: UUID,
        declaredIntent: String,
        visitedTitle: String,
        visitedURL: String,
        platform: TunnelPlatform
    ) async -> GeneratedStudyNotePayload {
        let cleanTitle = visitedTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? declaredIntent
            : visitedTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        if let apiKey = AppSecrets.llmAPIKey {
            let transcriptSnippet = await fetchYouTubeCaptionSnippetIfAvailable(urlString: visitedURL)
            if let remote = try? await summarizeWithLLM(
                intent: declaredIntent,
                title: cleanTitle,
                transcript: transcriptSnippet,
                apiKey: apiKey
            ) {
                return GeneratedStudyNotePayload(
                    sessionID: sessionID,
                    sourceTitle: cleanTitle,
                    sourceURLString: visitedURL.isEmpty ? platform.entryURL.absoluteString : visitedURL,
                    takeawaysMarkdown: remote.bullets.map { "- \($0)" }.joined(separator: "\n"),
                    flashcards: remote.flashcards
                )
            }
        }

        return Self.buildLocalStudyNotePayload(
            sessionID: sessionID,
            declaredIntent: declaredIntent,
            visitedTitle: cleanTitle,
            visitedURL: visitedURL.isEmpty ? platform.entryURL.absoluteString : visitedURL
        )
    }

    public static func buildLocalStudyNotePayload(
        sessionID: UUID,
        declaredIntent: String,
        visitedTitle: String,
        visitedURL: String
    ) -> GeneratedStudyNotePayload {
        let bullets = [
            "Focused directly on '\(declaredIntent)' without algorithmic feed detours.",
            "Core resource reviewed: \(visitedTitle).",
            "Key action: write one 2-line recall summary before moving to the next task."
        ]
        let flashcards = [
            TunnelFlashcard(
                question: "Core takeaway from \(visitedTitle)?",
                answer: "Summarize the primary mental model behind \(declaredIntent) in your own words."
            ),
            TunnelFlashcard(
                question: "How does this apply next?",
                answer: "Use the technique directly inside your active project without re-watching."
            )
        ]

        return GeneratedStudyNotePayload(
            sessionID: sessionID,
            sourceTitle: visitedTitle,
            sourceURLString: visitedURL,
            takeawaysMarkdown: bullets.map { "- \($0)" }.joined(separator: "\n"),
            flashcards: flashcards
        )
    }

    public static func decodeFlashcards(from json: String) -> [TunnelFlashcard] {
        guard let data = json.data(using: .utf8),
              let cards = try? JSONDecoder().decode([TunnelFlashcard].self, from: data) else {
            return []
        }
        return cards
    }

    // MARK: - Helpers
    private func fetchYouTubeCaptionSnippetIfAvailable(urlString: String) async -> String? {
        guard let url = URL(string: urlString),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let videoID = components.queryItems?.first(where: { $0.name == "v" })?.value,
              !videoID.isEmpty,
              let watchURL = URL(string: "https://www.youtube.com/watch?v=\(videoID)") else {
            return nil
        }

        guard let (data, _) = try? await urlSession.data(from: watchURL),
              let html = String(data: data, encoding: .utf8) else {
            return nil
        }

        // Extract lightweight meta description cleanly without fragile scraping deps
        if let startRange = html.range(of: "\"shortDescription\":\""),
           let endRange = html[startRange.upperBound...].range(of: "\",") {
            let raw = String(html[startRange.upperBound..<endRange.lowerBound])
                .replacingOccurrences(of: "\\n", with: " ")
            return String(raw.prefix(1500))
        }
        return nil
    }

    private func summarizeWithLLM(
        intent: String,
        title: String,
        transcript: String?,
        apiKey: String
    ) async throws -> (bullets: [String], flashcards: [TunnelFlashcard]) {
        let contextText = transcript ?? "No transcript available; base takeaways strictly on the session goal and title."
        let prompt = """
        Summarize a completed focus session cleanly as JSON:
        {"bullets": ["point 1", "point 2", "point 3"], "flashcards": [{"question": "...", "answer": "..."}, {"question": "...", "answer": "..."}]}
        Session Intent: \(intent)
        Resource Title: \(title)
        Context: \(contextText)
        Keep each bullet under 18 words. Keep each flashcard question under 8 words.
        """

        let responseData: Data
        if apiKey.hasPrefix("AIza") {
            let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let body: [String: Any] = [
                "contents": [["parts": [["text": prompt]]]],
                "generationConfig": ["temperature": 0.2, "responseMimeType": "application/json"]
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, _) = try await urlSession.data(for: req)

            struct GemEnv: Decodable {
                struct Cand: Decodable {
                    struct Content: Decodable {
                        struct Part: Decodable { let text: String? }
                        let parts: [Part]
                    }
                    let content: Content
                }
                let candidates: [Cand]
            }
            let env = try JSONDecoder().decode(GemEnv.self, from: data)
            guard let text = env.candidates.first?.content.parts.first?.text,
                  let inner = text.data(using: .utf8) else {
                throw URLError(.cannotParseResponse)
            }
            responseData = inner
        } else {
            let endpoint = apiKey.hasPrefix("gsk_")
                ? URL(string: "https://api.groq.com/openai/v1/chat/completions")!
                : URL(string: "https://api.openai.com/v1/chat/completions")!
            let model = apiKey.hasPrefix("gsk_") ? "openai/gpt-oss-20b" : "gpt-4o-mini"

            var req = URLRequest(url: endpoint)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            var body: [String: Any] = [
                "model": model,
                "temperature": 0.2,
                "response_format": ["type": "json_object"],
                "messages": [["role": "user", "content": prompt]]
            ]
            if apiKey.hasPrefix("gsk_") {
                body["reasoning_effort"] = "low"
            }
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, _) = try await urlSession.data(for: req)

            struct OAIEnv: Decodable {
                struct Choice: Decodable {
                    struct Msg: Decodable { let content: String }
                    let message: Msg
                }
                let choices: [Choice]
            }
            let env = try JSONDecoder().decode(OAIEnv.self, from: data)
            guard let text = env.choices.first?.message.content,
                  let inner = text.data(using: .utf8) else {
                throw URLError(.cannotParseResponse)
            }
            responseData = inner
        }

        struct RawCard: Decodable { let question: String; let answer: String }
        struct SummaryPayload: Decodable {
            let bullets: [String]
            let flashcards: [RawCard]
        }
        let parsed = try JSONDecoder().decode(SummaryPayload.self, from: responseData)
        let cards = parsed.flashcards.map { TunnelFlashcard(question: $0.question, answer: $0.answer) }
        return (Array(parsed.bullets.prefix(3)), Array(cards.prefix(2)))
    }
}
