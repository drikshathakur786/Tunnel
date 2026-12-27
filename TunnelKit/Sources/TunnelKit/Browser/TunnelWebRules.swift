import Foundation

public enum TunnelNavigationDecision: Equatable, Sendable {
    case allow
    case block(reason: String)
}

public enum TunnelWebRules {
    /// Builds a direct, purpose-driven landing URL that bypasses each platform's Home Feed.
    public static func entryURL(for platform: TunnelPlatform, intent: String) -> URL {
        let cleaned = intent.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = cleaned.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        switch platform {
        case .youtube:
            if query.isEmpty {
                return URL(string: "https://m.youtube.com/results?search_query=tutorial")!
            }
            return URL(string: "https://m.youtube.com/results?search_query=\(query)")!

        case .instagram:
            return URL(string: "https://www.instagram.com/direct/inbox/")!

        case .reddit:
            if query.isEmpty {
                return URL(string: "https://www.reddit.com/search/")!
            }
            return URL(string: "https://www.reddit.com/search/?q=\(query)")!

        case .x:
            if query.isEmpty {
                return URL(string: "https://x.com/search")!
            }
            return URL(string: "https://x.com/search?q=\(query)&src=typed_query")!
        }
    }

    /// Evaluates whether a navigation target belongs inside Tunnel Mode or hits an algorithmic feed trap.
    public static func evaluateNavigation(url: URL, for platform: TunnelPlatform) -> TunnelNavigationDecision {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return .block(reason: "Unsupported URL scheme")
        }

        let host = (url.host ?? "").lowercased()
        let authHelperHosts: Set<String> = [
            "accounts.google.com",
            "accounts.youtube.com",
            "consent.youtube.com",
            "www.facebook.com"
        ]

        if authHelperHosts.contains(host) {
            return .allow
        }

        guard platform.allowedHosts.contains(host) else {
            return .block(reason: "External domain outside \(platform.displayName)")
        }

        let path = url.path.lowercased()

        switch platform {
        case .youtube:
            if path == "/" || path.isEmpty {
                return .block(reason: "Blocked YouTube Home Feed")
            }
            if path.hasPrefix("/shorts") {
                return .block(reason: "Blocked YouTube Shorts")
            }
            if path.hasPrefix("/feed") && !path.hasPrefix("/feed/subscriptions") {
                return .block(reason: "Blocked YouTube algorithmic feed")
            }
            return .allow

        case .instagram:
            if path == "/" || path.isEmpty {
                return .block(reason: "Blocked Instagram Home Feed")
            }
            if path.hasPrefix("/reels") || path.hasPrefix("/reel/") {
                return .block(reason: "Blocked Instagram Reels")
            }
            if path.hasPrefix("/explore") {
                return .block(reason: "Blocked Instagram Explore")
            }
            return .allow

        case .reddit:
            if path == "/" || path.isEmpty || path.hasPrefix("/r/popular") || path.hasPrefix("/r/all") {
                return .block(reason: "Blocked Reddit infinite feed")
            }
            return .allow

        case .x:
            if path == "/" || path.isEmpty || path == "/home" {
                return .block(reason: "Blocked X For You timeline")
            }
            if path.hasPrefix("/explore") || path.hasPrefix("/i/trends") {
                return .block(reason: "Blocked X Explore feed")
            }
            return .allow
        }
    }

    /// Generates WebKit WKContentRuleList JSON rules that hide distracting UI selectors at compile level.
    public static func contentRuleListJSON(for platform: TunnelPlatform) -> String {
        let selectors: [String]
        switch platform {
        case .youtube:
            selectors = [
                "ytm-reel-shelf-renderer",
                "ytd-reel-shelf-renderer",
                "ytm-pivot-bar-item-renderer:nth-child(2)",
                "ytm-rich-grid-renderer",
                "ytd-rich-grid-renderer",
                "ytm-item-section-renderer[section-identifier='related-items']",
                "#related",
                "#comments",
                "ytm-comments-entry-point-header-renderer",
                "ytm-engagement-panel-section-list-renderer"
            ]
        case .instagram:
            selectors = [
                "main[role='main'] article",
                "a[href*='/reels/']",
                "a[href*='/explore/']",
                "div[role='menu'] a[href='/']"
            ]
        case .reddit:
            selectors = [
                "shreddit-feed",
                "faceplate-tracker[noun='popular']",
                "[data-testid='frontpage-sidebar']",
                "aside"
            ]
        case .x:
            selectors = [
                "[aria-label='Timeline: Explore']",
                "[data-testid='sidebarColumn']",
                "a[href='/explore']"
            ]
        }

        let joinedSelectors = selectors.joined(separator: ", ")
        let rules: [[String: Any]] = [
            [
                "trigger": ["url-filter": ".*"],
                "action": [
                    "type": "css-display-none",
                    "selector": joinedSelectors
                ]
            ]
        ]

        guard let data = try? JSONSerialization.data(withJSONObject: rules, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return json
    }

    /// Generates injected JavaScript that enforces feed stripping across SPA route changes,
    /// disables HTML5 autoplay, and posts live page title/URL telemetry back to Swift.
    public static func domStripperScript(for platform: TunnelPlatform) -> String {
        let cssSelectors: String
        let blockPathsArray: String

        switch platform {
        case .youtube:
            cssSelectors = """
            ytm-reel-shelf-renderer,
            ytd-reel-shelf-renderer,
            ytm-rich-grid-renderer,
            ytd-rich-grid-renderer,
            ytm-comments-entry-point-header-renderer,
            ytm-item-section-renderer[section-identifier="related-items"],
            #related,
            #comments,
            a[href^="/shorts"] {
                display: none !important;
                visibility: hidden !important;
                height: 0 !important;
                overflow: hidden !important;
            }
            """
            blockPathsArray = "['/shorts', '/feed/trending', '/feed/explore']"

        case .instagram:
            cssSelectors = """
            a[href*="/reels"],
            a[href*="/explore"],
            [aria-label="Reels"],
            [aria-label="Explore"] {
                display: none !important;
            }
            """
            blockPathsArray = "['/reels', '/reel/', '/explore']"

        case .reddit:
            cssSelectors = """
            a[href="/r/popular/"],
            a[href="/r/all/"],
            [data-testid="frontpage-sidebar"],
            shreddit-feed[feed-type="popular"] {
                display: none !important;
            }
            """
            blockPathsArray = "['/r/popular', '/r/all']"

        case .x:
            cssSelectors = """
            [data-testid="sidebarColumn"],
            [aria-label="Timeline: Explore"],
            a[href="/explore"] {
                display: none !important;
            }
            """
            blockPathsArray = "['/explore', '/home']"
        }

        return """
        (function() {
            if (window.__tunnelInstalled) { return; }
            window.__tunnelInstalled = true;

            const STYLE_ID = '__tunnel_stripper_style';
            const BLOCKED_PREFIXES = \(blockPathsArray);

            function ensureStyle() {
                if (!document.head) { return; }
                let style = document.getElementById(STYLE_ID);
                if (!style) {
                    style = document.createElement('style');
                    style.id = STYLE_ID;
                    style.textContent = `\(cssSelectors)`;
                    document.head.appendChild(style);
                }
            }

            function stripDynamicDistractions() {
                ensureStyle();

                // Remove Shorts pivot buttons by accessible text
                document.querySelectorAll('ytm-pivot-bar-item-renderer, a[role="tab"], button').forEach((el) => {
                    const text = (el.innerText || el.getAttribute('aria-label') || '').trim().toLowerCase();
                    if (text === 'shorts' || text === 'reels' || text === 'explore') {
                        el.style.setProperty('display', 'none', 'important');
                    }
                });

                // Prevent autoplay toggle and pause background algorithmic loops
                document.querySelectorAll('button[aria-label*="Autoplay"]').forEach((btn) => {
                    if (btn.getAttribute('aria-checked') === 'true') {
                        btn.click();
                    }
                });
            }

            let lastSentURL = '';
            let lastSentTitle = '';
            function reportTelemetryIfChanged() {
                const currentURL = window.location.href || '';
                const currentTitle = document.title || '';
                const pathLower = (window.location.pathname || '').toLowerCase();

                for (const prefix of BLOCKED_PREFIXES) {
                    if (pathLower.startsWith(prefix)) {
                        window.webkit?.messageHandlers?.tunnelTelemetry?.postMessage({
                            type: 'blocked_spa_route',
                            url: currentURL,
                            title: currentTitle,
                            reason: 'Blocked ' + prefix
                        });
                        if (window.history.length > 1) {
                            window.history.back();
                        }
                        return;
                    }
                }

                if (currentURL !== lastSentURL || currentTitle !== lastSentTitle) {
                    lastSentURL = currentURL;
                    lastSentTitle = currentTitle;
                    window.webkit?.messageHandlers?.tunnelTelemetry?.postMessage({
                        type: 'page_changed',
                        url: currentURL,
                        title: currentTitle
                    });
                }
            }

            document.addEventListener('DOMContentLoaded', () => {
                stripDynamicDistractions();
                reportTelemetryIfChanged();
            });

            const observer = new MutationObserver(() => {
                stripDynamicDistractions();
                reportTelemetryIfChanged();
            });

            if (document.documentElement) {
                observer.observe(document.documentElement, { childList: true, subtree: true });
            }

            setInterval(() => {
                stripDynamicDistractions();
                reportTelemetryIfChanged();
            }, 900);
        })();
        """
    }
}
