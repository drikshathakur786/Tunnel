import Foundation

public struct IntentClassificationRequest: Codable, Hashable, Sendable {
    public let declaredIntent: String
    public let pageURL: String
    public let pageTitle: String
    public let channelOrAuthor: String

    public init(
        declaredIntent: String,
        pageURL: String,
        pageTitle: String,
        channelOrAuthor: String = ""
    ) {
        self.declaredIntent = declaredIntent
        self.pageURL = pageURL
        self.pageTitle = pageTitle
        self.channelOrAuthor = channelOrAuthor
    }
}

public struct IntentClassificationResult: Codable, Equatable, Sendable {
    public let isAligned: Bool
    public let confidence: Double
    public let category: String
    public let shortReason: String
    public let source: String
    public let latencyMs: Double

    public init(
        isAligned: Bool,
        confidence: Double,
        category: String,
        shortReason: String,
        source: String = "on-device",
        latencyMs: Double = 0
    ) {
        self.isAligned = isAligned
        self.confidence = confidence
        self.category = category
        self.shortReason = shortReason
        self.source = source
        self.latencyMs = latencyMs
    }
}

public actor IntentClassifierService {
    public static let shared = IntentClassifierService()

    private let urlSession: URLSession
    private let apiKeyProvider: @Sendable () -> String?
    private var cache: [String: IntentClassificationResult] = [:]

    public init(apiKeyProvider: (@Sendable () -> String?)? = nil) {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 10
        self.urlSession = URLSession(configuration: config)
        self.apiKeyProvider = apiKeyProvider ?? { AppSecrets.llmAPIKey }
    }

    /// Returns true only when the user is viewing actual content (watch page, article, post)
    /// rather than neutral search/login navigation chrome.
    public static func shouldEvaluateContent(urlString: String, title: String) -> Bool {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleanTitle.isEmpty,
              cleanTitle != "youtube",
              cleanTitle != "instagram",
              cleanTitle != "reddit",
              cleanTitle != "x" else {
            return false
        }

        guard let url = URL(string: urlString),
              let path = url.path.lowercased() as String? else {
            return false
        }

        if path.hasPrefix("/results") || path.hasPrefix("/search") || path.hasPrefix("/direct") || path.hasPrefix("/accounts") {
            return false
        }

        return path.hasPrefix("/watch") || path.contains("/comments/") || path.contains("/status/") || path.hasPrefix("/p/")
    }

    public func classify(_ request: IntentClassificationRequest) async -> IntentClassificationResult {
        let cacheKey = "\(request.declaredIntent.lowercased())|\(request.pageTitle.lowercased())"
        if let cached = cache[cacheKey] {
            return cached
        }

        let start = CFAbsoluteTimeGetCurrent()

        if let apiKey = apiKeyProvider() {
            if let remote = try? await classifyWithLLM(request: request, apiKey: apiKey) {
                let elapsed = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                let stamped = IntentClassificationResult(
                    isAligned: remote.isAligned,
                    confidence: remote.confidence,
                    category: remote.category,
                    shortReason: remote.shortReason,
                    source: remote.source,
                    latencyMs: elapsed
                )
                cache[cacheKey] = stamped
                return stamped
            }
        }

        let local = Self.evaluateLocally(request)
        let elapsed = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
        let stamped = IntentClassificationResult(
            isAligned: local.isAligned,
            confidence: local.confidence,
            category: local.category,
            shortReason: local.shortReason,
            source: local.source,
            latencyMs: elapsed
        )
        cache[cacheKey] = stamped
        return stamped
    }

    // MARK: - Live LLM Structured JSON Call
    private func classifyWithLLM(request: IntentClassificationRequest, apiKey: String) async throws -> IntentClassificationResult {
        let systemPrompt = """
        You are Tunnel's intent-alignment classifier. Decide if the user's current webpage/video matches their declared focus intent.
        Respond strictly with JSON matching: {"isAligned": boolean, "confidence": number, "category": string, "shortReason": string}.
        Allow direct topic matches and closely related technical subtopics or tutorials in the same learning domain as isAligned: true.
        Flag entertainment, clickbait, gaming, memes, vlogs, sports highlights, or unrelated homonyms as isAligned: false.
        """
        let userPrompt = """
        Declared Intent: \(request.declaredIntent)
        Page Title: \(request.pageTitle)
        Channel/Author: \(request.channelOrAuthor)
        Page URL: \(request.pageURL)
        """

        if apiKey.hasPrefix("AIza") {
            return try await callGemini(systemPrompt: systemPrompt, userPrompt: userPrompt, apiKey: apiKey)
        } else if apiKey.hasPrefix("gsk_") {
            return try await callOpenAICompatible(
                endpoint: URL(string: "https://api.groq.com/openai/v1/chat/completions")!,
                model: "openai/gpt-oss-20b",
                systemPrompt: systemPrompt,
                userPrompt: userPrompt,
                apiKey: apiKey,
                provider: "groq"
            )
        } else {
            return try await callOpenAICompatible(
                endpoint: URL(string: "https://api.openai.com/v1/chat/completions")!,
                model: "gpt-4o-mini",
                systemPrompt: systemPrompt,
                userPrompt: userPrompt,
                apiKey: apiKey,
                provider: "openai"
            )
        }
    }

    private func callGemini(systemPrompt: String, userPrompt: String, apiKey: String) async throws -> IntentClassificationResult {
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "contents": [
                ["parts": [["text": "\(systemPrompt)\n\n\(userPrompt)"]]]
            ],
            "generationConfig": [
                "temperature": 0.1,
                "responseMimeType": "application/json"
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await urlSession.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        struct GeminiEnvelope: Decodable {
            struct Candidate: Decodable {
                struct Content: Decodable {
                    struct Part: Decodable { let text: String? }
                    let parts: [Part]
                }
                let content: Content
            }
            let candidates: [Candidate]
        }

        let envelope = try JSONDecoder().decode(GeminiEnvelope.self, from: data)
        guard let jsonText = envelope.candidates.first?.content.parts.first?.text,
              let jsonData = jsonText.data(using: .utf8) else {
            throw URLError(.cannotParseResponse)
        }
        return try parseStructuredJSON(jsonData, source: "gemini-2.5-flash")
    }

    private func callOpenAICompatible(
        endpoint: URL,
        model: String,
        systemPrompt: String,
        userPrompt: String,
        apiKey: String,
        provider: String
    ) async throws -> IntentClassificationResult {
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        var payload: [String: Any] = [
            "model": model,
            "temperature": 0.1,
            "response_format": ["type": "json_object"],
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt]
            ]
        ]
        if provider == "groq" {
            payload["reasoning_effort"] = "low"
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await urlSession.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        struct OpenAIEnvelope: Decodable {
            struct Choice: Decodable {
                struct Msg: Decodable { let content: String }
                let message: Msg
            }
            let choices: [Choice]
        }

        let envelope = try JSONDecoder().decode(OpenAIEnvelope.self, from: data)
        guard let content = envelope.choices.first?.message.content,
              let jsonData = content.data(using: .utf8) else {
            throw URLError(.cannotParseResponse)
        }
        return try parseStructuredJSON(jsonData, source: provider)
    }

    private func parseStructuredJSON(_ data: Data, source: String) throws -> IntentClassificationResult {
        struct Payload: Decodable {
            let isAligned: Bool
            let confidence: Double?
            let category: String?
            let shortReason: String?
        }
        let parsed = try JSONDecoder().decode(Payload.self, from: data)
        return IntentClassificationResult(
            isAligned: parsed.isAligned,
            confidence: parsed.confidence ?? 0.9,
            category: parsed.category ?? "Classification",
            shortReason: parsed.shortReason ?? (parsed.isAligned ? "Matches declared session intent." : "Content falls outside declared focus goal."),
            source: source
        )
    }

    // MARK: - On-Device Deterministic Heuristic Fallback
    public static func evaluateLocally(_ request: IntentClassificationRequest) -> IntentClassificationResult {
        let intentTokens = meaningfulTokens(from: request.declaredIntent)
        let combinedContent = "\(request.pageTitle) \(request.channelOrAuthor)".lowercased()
        let contentTokens = meaningfulTokens(from: combinedContent)

        let entertainmentSignals: Set<String> = [
            "funny", "funniest", "prank", "pranks", "meme", "memes", "roast", "comedy", "standup",
            "gossip", "drama", "cricket", "ipl", "highlights", "trailer", "teaser",
            "bigg", "boss", "gaming", "gameplay", "minecraft", "valorant", "bgmi",
            "fortnite", "gta", "unboxing", "vlog", "vlogs", "compilation", "laugh",
            "celebrity", "song", "songs", "music", "lyrics", "dance", "match",
            "podcast", "clips", "fails", "fail", "snake", "crocodile", "raid",
            "couple", "romantic", "lifestyle", "makeover", "relaxation", "painting",
            "asmr", "coffee", "harvest", "treasure", "wedding", "lehenga", "fashion",
            "sketches", "hollywood", "bollywood", "eras", "horror", "football", "f1", "formula"
        ]

        let studyContextSignals: Set<String> = [
            "tutorial", "lecture", "course", "deep", "dive",
            "actor", "concurrency", "swift", "swiftui", "swiftdata", "python",
            "programming", "cod", "algorithm", "system", "design", "react",
            "docker", "rust", "java", "interview", "prep", "calculus", "physics",
            "chemistry", "documentation", "docs", "xcode", "ios", "guide", "lesson",
            "leetcode", "neetcode", "striver", "bytebytego", "cach", "cache", "hash",
            "cdn", "postgres", "postgresql", "explain", "mvcc", "vacuum",
            "eigenvalue", "eigenvector", "matrix", "diagonalization", "polynomial",
            "svd", "decomposition", "spectral", "orthogonal", "aldol", "carbocation",
            "elimination", "substitution", "nucleophilic", "electrophilic",
            "spring", "microservice", "kafka", "jpa", "borrow", "cargo", "lifetimes"
        ]

        // Check both raw & stemmed entertainment signals so "-ing" stemming never hides a trap word
        let rawContentTokens = Set(
            combinedContent
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { $0.count >= 2 }
        )
        let hitEntertainment = contentTokens.union(rawContentTokens).intersection(entertainmentSignals)
        let intentAskedForEntertainment = !intentTokens.intersection(entertainmentSignals).isEmpty

        if !hitEntertainment.isEmpty && !intentAskedForEntertainment {
            let flagged = hitEntertainment.sorted().prefix(2).joined(separator: ", ")
            return IntentClassificationResult(
                isAligned: false,
                confidence: 0.92,
                category: "Distraction Drift",
                shortReason: "Detected off-topic entertainment signals (\(flagged)) unrelated to '\(request.declaredIntent)'.",
                source: "on-device-heuristic"
            )
        }

        let overlap = intentTokens.intersection(contentTokens)
        if !overlap.isEmpty {
            let confidence = min(0.96, 0.74 + Double(overlap.count) * 0.08)
            return IntentClassificationResult(
                isAligned: true,
                confidence: confidence,
                category: "On-Topic Match",
                shortReason: "Matches declared intent keywords (\(overlap.sorted().prefix(3).joined(separator: ", "))).",
                source: "on-device-heuristic"
            )
        }

        let hasStudySignal = !contentTokens.intersection(studyContextSignals).isEmpty
        let intentHasStudySignal = !intentTokens.intersection(studyContextSignals).isEmpty
        if hasStudySignal && intentHasStudySignal {
            return IntentClassificationResult(
                isAligned: true,
                confidence: 0.79,
                category: "Educational Context",
                shortReason: "Educational content aligns with technical study goal.",
                source: "on-device-heuristic"
            )
        }

        return IntentClassificationResult(
            isAligned: false,
            confidence: 0.80,
            category: "Topic Drift",
            shortReason: "'\(request.pageTitle)' shows zero overlap with '\(request.declaredIntent)'.",
            source: "on-device-heuristic"
        )
    }

    private static func meaningfulTokens(from text: String) -> Set<String> {
        let stopwords: Set<String> = [
            "the", "a", "an", "to", "for", "of", "in", "on", "with", "and",
            "or", "is", "are", "how", "what", "why", "learning", "learn",
            "watching", "watch", "study", "studying", "youtube", "video",
            "part", "ep", "episode", "2025", "2026"
        ]
        let parts = text
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 2 && !stopwords.contains($0) }
            .map { stemToken($0) }
        return Set(parts)
    }

    private static func stemToken(_ word: String) -> String {
        if word.hasSuffix("ies") && word.count > 4 {
            return String(word.dropLast(3)) + "y"
        }
        if word.hasSuffix("ing") && word.count > 5 {
            return String(word.dropLast(3))
        }
        if word.hasSuffix("s") && !word.hasSuffix("ss") && word.count > 4 {
            return String(word.dropLast())
        }
        return word
    }
}
