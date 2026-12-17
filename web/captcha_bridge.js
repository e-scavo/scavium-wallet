/* First-party bridge. Never loads third-party code in the Wallet origin. */
(() => {
  "use strict";
  const wallet = "https://wallet.testnet.scavium.network";
  const solver = "https://captcha.wallet.testnet.scavium.network";
  let active = null;
  let activeFrame = null;
  function ownsFocus() {
    return active !== null && activeFrame !== null && !document.hidden &&
      document.hasFocus() && document.activeElement === activeFrame;
  }
  function cancel() { if (active) active(""); }
  function open(siteKey) {
    cancel();
    if (location.origin !== wallet || typeof siteKey !== "string" ||
        !/^[A-Za-z0-9_-]{1,256}$/.test(siteKey)) return Promise.resolve("");
    return new Promise(resolve => {
      const previousFocus = document.activeElement;
      const nonce = Array.from(crypto.getRandomValues(new Uint8Array(16)),
        b => b.toString(16).padStart(2, "0")).join("");
      const overlay = document.createElement("div");
      overlay.setAttribute("role", "dialog");
      overlay.setAttribute("aria-modal", "true");
      overlay.setAttribute("aria-label", "Faucet verification");
      overlay.style.cssText = "position:fixed;inset:0;z-index:2147483647;display:flex;align-items:center;justify-content:center;background:#0009;";
      const panel = document.createElement("div");
      panel.style.cssText = "background:#fff;color:#111;padding:16px;border-radius:12px;width:min(380px,95vw);box-sizing:border-box;font:16px system-ui;";
      const title = document.createElement("p");
      title.textContent = "Verify Faucet request";
      const iframe = document.createElement("iframe");
      iframe.title = "Isolated Turnstile verification";
      iframe.setAttribute("sandbox", "allow-scripts allow-same-origin");
      iframe.referrerPolicy = "no-referrer";
      iframe.style.cssText = "width:100%;height:160px;border:0;";
      const button = document.createElement("button");
      button.type = "button";
      button.textContent = "Cancel verification";
      panel.append(title, iframe, button);
      overlay.append(panel);
      let ready = false;
      let done = false;
      const timer = setTimeout(() => finish(""), 120000);
      function finish(token) {
        if (done) return;
        done = true;
        clearTimeout(timer);
        window.removeEventListener("message", receive);
        document.removeEventListener("visibilitychange", visibility);
        overlay.remove();
        if (active === finish) {
          active = null;
          activeFrame = null;
        }
        // Restore only the pre-existing local control, never focus another origin.
        if (!document.hidden && document.hasFocus() && previousFocus?.isConnected) {
          try { previousFocus.focus?.({preventScroll:true}); } catch (_) {}
        }
        resolve(token);
      }
      function visibility() { if (document.hidden) finish(""); }
      function receive(event) {
        if (event.origin !== solver || event.source !== iframe.contentWindow ||
            !event.data || typeof event.data !== "object") return;
        const data = event.data;
        if (!ready && data.type === "scavium-captcha-ready") {
          ready = true;
          iframe.contentWindow.postMessage({type:"scavium-captcha-start", nonce, siteKey}, solver);
        } else if (ready && data.nonce === nonce) {
          if (data.type === "scavium-captcha-token" && typeof data.token === "string" &&
              data.token.length > 0 && data.token.length <= 2048) finish(data.token);
          else if (data.type === "scavium-captcha-error") finish("");
        }
      }
      active = finish;
      activeFrame = iframe;
      button.addEventListener("click", () => finish(""));
      window.addEventListener("message", receive);
      document.addEventListener("visibilitychange", visibility);
      iframe.src = solver + "/index.html";
      document.body.append(overlay);
    });
  }
  window.scaviumCaptcha = Object.freeze({open, cancel, ownsFocus});
})();
