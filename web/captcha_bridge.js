/* First-party bridge. Never loads third-party code in the Wallet origin. */
(() => {
  "use strict";
  const wallet = "https://wallet.testnet.scavium.network";
  const solver = "https://captcha.wallet.testnet.scavium.network";
  let active = null;
  let activeFrame = null;
  let activeControl = null;
  let activeUntil = 0;
  let returningUntil = 0;
  let returnTimer = null;
  const returnMs = 1000;
  function diagnostic(stage) { console.info("[SCAVIUM CAPTCHA Wallet 26.2.3] " + stage); }
  function foreground() {
    return !document.hidden && document.hasFocus();
  }
  function clearReturn() {
    returningUntil = 0;
    clearTimeout(returnTimer);
    returnTimer = null;
  }
  function focusState() {
    if (document.hidden) return 0;
    if (active && activeFrame) {
      if (!activeFrame.isConnected || performance.now() >= activeUntil) return 0;
      // The window blur event may precede the DOM activeElement update.
      return foreground() && (document.activeElement === activeFrame ||
        document.activeElement === activeControl) ? 2 : 1;
    }
    if (returningUntil && performance.now() < returningUntil) {
      return foreground() ? 3 : 1;
    }
    return 0;
  }
  function ownsFocus() { return focusState() === 2; }
  function cancel() {
    clearReturn();
    if (active) active("", false);
  }
  // Also revoke any return handoff if the page becomes hidden after settlement.
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) {
      if (active || returningUntil) diagnostic("parent-hidden-revoked");
      cancel();
    }
  });
  // A new local user action ends the return handoff; it cannot spill into
  // review/signing or any other workflow.
  document.addEventListener("pointerdown", clearReturn, true);
  document.addEventListener("keydown", clearReturn, true);
  function open(siteKey) {
    cancel();
    if (location.origin !== wallet || !foreground() || typeof siteKey !== "string" ||
        !/^[A-Za-z0-9_-]{1,256}$/.test(siteKey)) return Promise.resolve("");
    return new Promise(resolve => {
      const previousFocus = document.activeElement;
      diagnostic("parent-open");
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
      function finish(token, allowReturn = true) {
        if (done) return;
        done = true;
        clearTimeout(timer);
        window.removeEventListener("message", receive);
        // Keep a narrow, local handoff alive before removing the focused iframe.
        // Never restore focus or deliver a token to a background document.
        const localReturn = allowReturn && foreground() && iframe.isConnected;
        if (performance.now() >= activeUntil) token = "";
        if (localReturn) {
          diagnostic("parent-local-return");
          returningUntil = performance.now() + returnMs;
          returnTimer = setTimeout(clearReturn, returnMs);
          // Focus a first-party control while the foreign frame still exists,
          // so the browser emits its real window focus event to Flutter.
          try { button.focus({preventScroll:true}); } catch (_) {}
        } else {
          token = "";
          clearReturn();
        }
        if (active === finish) {
          active = null;
          activeFrame = null;
          activeControl = null;
          activeUntil = 0;
        }
        overlay.remove();
        if (localReturn && foreground() && previousFocus?.isConnected) {
          try { previousFocus.focus?.({preventScroll:true}); } catch (_) {}
        }
        if (!foreground()) token = "";
        diagnostic(token ? "parent-token-delivered" : "parent-no-token");
        resolve(token);
      }
      function receive(event) {
        if (!iframe.isConnected || event.origin !== solver || event.source !== iframe.contentWindow ||
            !event.data || typeof event.data !== "object") return;
        const data = event.data;
        if (!ready && data.type === "scavium-captcha-ready") {
          ready = true;
          iframe.contentWindow.postMessage({type:"scavium-captcha-start", nonce, siteKey}, solver);
        } else if (ready && data.nonce === nonce) {
          if (data.type === "scavium-captcha-token" && typeof data.token === "string" &&
              data.token.length > 0 && data.token.length <= 2048) {
            diagnostic("parent-token-received");
            finish(data.token);
          }
          else if (data.type === "scavium-captcha-error") finish("");
        }
      }
      active = finish;
      activeFrame = iframe;
      activeControl = button;
      activeUntil = performance.now() + 120000;
      button.addEventListener("click", () => finish(""));
      window.addEventListener("message", receive);
      iframe.src = solver + "/index.html";
      document.body.append(overlay);
      if (foreground()) {
        try { button.focus({preventScroll:true}); } catch (_) {}
      }
    });
  }
  window.scaviumCaptcha = Object.freeze({open, cancel, ownsFocus, focusState});
})();
