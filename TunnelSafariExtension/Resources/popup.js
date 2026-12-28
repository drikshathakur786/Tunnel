document.addEventListener("DOMContentLoaded", async () => {
  const headline = document.getElementById("headline");
  const subtext = document.getElementById("subtext");

  if (typeof browser !== "undefined" && browser.runtime && browser.runtime.sendNativeMessage) {
    try {
      const response = await browser.runtime.sendNativeMessage("com.driksha.tunnel", { action: "status" });
      if (response && response.activeIntent) {
        headline.textContent = response.activeIntent;
        subtext.textContent = `Active session on ${(response.activePlatform || "web").toUpperCase()} • ${response.blockedCount || 0} cuts`;
      }
    } catch (_) {
      // Extension falls back cleanly when native bridge is unavailable
    }
  }
});
