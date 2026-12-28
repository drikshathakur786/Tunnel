(function () {
  if (window.__tunnelSafariInstalled) { return; }
  window.__tunnelSafariInstalled = true;

  const BLOCKED_ROUTES = [
    { hosts: ["youtube.com"], prefixes: ["/shorts", "/feed/trending", "/feed/explore"], redirect: "/results?search_query=study" },
    { hosts: ["instagram.com"], prefixes: ["/reels", "/reel/", "/explore"], redirect: "/direct/inbox/" },
    { hosts: ["reddit.com"], prefixes: ["/r/popular", "/r/all"], redirect: "/search/" },
    { hosts: ["x.com", "twitter.com"], prefixes: ["/explore", "/home"], redirect: "/search" }
  ];

  function detectRuleSet() {
    const host = (window.location.hostname || "").toLowerCase();
    return BLOCKED_ROUTES.find((entry) => entry.hosts.some((h) => host.endsWith(h)));
  }

  function stripDynamicFeedNodes() {
    document.querySelectorAll('ytm-pivot-bar-item-renderer, a[role="tab"], button').forEach((el) => {
      const text = (el.innerText || el.getAttribute("aria-label") || "").trim().toLowerCase();
      if (text === "shorts" || text === "reels" || text === "explore") {
        el.style.setProperty("display", "none", "important");
      }
    });

    document.querySelectorAll('button[aria-label*="Autoplay"]').forEach((btn) => {
      if (btn.getAttribute("aria-checked") === "true") {
        btn.click();
      }
    });

    const rule = detectRuleSet();
    if (rule) {
      const path = (window.location.pathname || "").toLowerCase();
      if (path === "/" || rule.prefixes.some((p) => path.startsWith(p))) {
        window.location.replace(rule.redirect);
      }
    }
  }

  document.addEventListener("DOMContentLoaded", stripDynamicFeedNodes);
  const observer = new MutationObserver(stripDynamicFeedNodes);
  if (document.documentElement) {
    observer.observe(document.documentElement, { childList: true, subtree: true });
  }
  setInterval(stripDynamicFeedNodes, 900);
})();
