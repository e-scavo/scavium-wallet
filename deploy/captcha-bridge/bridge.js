(() => {
  "use strict";
  const parentOrigin = "https://wallet.testnet.scavium.network";
  const ownOrigin = "https://captcha.wallet.testnet.scavium.network";
  if (location.origin !== ownOrigin || window.parent === window) return;
  // Diagnostic categories are fixed; never emit payloads, keys, nonces,
  // tokens, exceptions, URLs or foreign-origin data.
  function diagnostic(stage, code) {
    const suffix = typeof code === "string" && /^[0-9]{6}$/.test(code)
      ? " code=" + code : "";
    console.info("[SCAVIUM CAPTCHA 26.2.1] " + stage + suffix);
  }
  let started = false;
  function receive(event) {
    if (started || event.origin !== parentOrigin || event.source !== window.parent) return;
    const d = event.data;
    if (!d || d.type !== "scavium-captcha-start" ||
        typeof d.nonce !== "string" || !/^[a-f0-9]{32}$/.test(d.nonce) ||
        typeof d.siteKey !== "string" || !/^[A-Za-z0-9_-]{1,256}$/.test(d.siteKey)) return;
    started = true;
    diagnostic("start-accepted");
    window.removeEventListener("message", receive);
    let completed = false;
    function finish(token, stage, code) {
      if (completed) return;
      completed = true;
      diagnostic(stage, code);
      status.textContent = token ? "Verified." : "Verification unavailable.";
      window.parent.postMessage(token ?
        {type:"scavium-captcha-token", nonce:d.nonce, token} :
        {type:"scavium-captcha-error", nonce:d.nonce}, parentOrigin);
    }
    const status = document.getElementById("status");
    const script = document.createElement("script");
    script.src = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
    script.onerror = () => finish("", "provider-script-load-failed");
    script.onload = () => {
      if (completed) return;
      diagnostic("provider-script-loaded");
      try {
        window.turnstile.ready(() => {
          if (completed) return;
          diagnostic("provider-ready");
          try {
            window.turnstile.render("#challenge", {
              sitekey: d.siteKey,
              callback: token => {
                if (typeof token !== "string" || token.length === 0 || token.length > 2048) {
                  finish("", "provider-invalid-response");
                } else {
                  finish(token, "provider-token-issued");
                }
              },
              "error-callback": code => {
                const safe = typeof code === "number" && Number.isInteger(code)
                  ? String(code) : code;
                finish("", "provider-error", safe);
                return true;
              },
              "expired-callback": () => finish("", "provider-expired"),
              "timeout-callback": () => finish("", "provider-timeout")
            });
            if (!completed) diagnostic("provider-rendered");
          } catch (_) { finish("", "provider-render-failed"); }
        });
      } catch (_) { finish("", "provider-ready-failed"); }
    };
    try { document.head.append(script); }
    catch (_) { finish("", "provider-script-append-failed"); }
  }
  window.addEventListener("message", receive);
  diagnostic("bridge-ready");
  window.parent.postMessage({type:"scavium-captcha-ready"}, parentOrigin);
})();
