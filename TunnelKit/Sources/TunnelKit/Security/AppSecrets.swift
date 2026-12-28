import Foundation

/// Reads environment configuration safely from Info.plist (populated via Secrets.xcconfig).
/// Never stores secret credentials in source code.
public enum AppSecrets {
    public static func value(forKey key: String, in bundle: Bundle = .main) -> String? {
        guard let raw = bundle.object(forInfoDictionaryKey: key) as? String else {
            return nil
        }
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty,
              !cleaned.contains("YOUR_"),
              !cleaned.hasPrefix("$(") else {
            return nil
        }
        return cleaned
    }

    public static var supabaseURL: URL? {
        guard let str = value(forKey: "TUNNEL_SUPABASE_URL") else { return nil }
        return URL(string: str)
    }

    public static var supabaseAnonKey: String? {
        value(forKey: "TUNNEL_SUPABASE_ANON_KEY")
    }

    public static var llmAPIKey: String? {
        value(forKey: "TUNNEL_LLM_API_KEY")
    }

    public static var appGroupID: String {
        value(forKey: "TUNNEL_APP_GROUP_ID") ?? "group.com.driksha.tunnel"
    }

    public static var isCloudConfigured: Bool {
        supabaseURL != nil && supabaseAnonKey != nil
    }
}
