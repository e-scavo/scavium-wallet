(() => {
  "use strict";
  const parentOrigin = "https://wallet.testnet.scavium.network";
  const ownOrigin = "https://captcha.wallet.testnet.scavium.network";
  if (location.origin !== ownOrigin || window.parent === window) return;
  let started = false;
  function receive(event) {
    if (started || event.origin !== parentOrigin || event.source !== window.parent) return;
    const d = event.data;
    if (!d || d.type !== "scavium-captcha-start" ||
        typeof d.nonce !== "string" || !/^[a-f0-9]{32}$/.test(d.nonce) ||
        typeof d.siteKey !== "string" || !/^[A-Za-z0-9_-]{1,256}$/.test(d.siteKey)) return;
    started = true;
    window.removeEventListener("message", receive);
    let completed = false;
    function finish(token) {
      if (completed) return;
      completed = true;
      status.textContent = token ? "Verified." : "Verification unavailable.";
      window.parent.postMessage(token ?
        {type:"scavium-captcha-token", nonce:d.nonce, token} :
        {type:"scavium-captcha-error", nonce:d.nonce}, parentOrigin);
    }
    const status = document.getElementById("status");
    const script = document.createElement("script");
    script.src = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
    script.onerror = () => finish("");
    script.onload = () => {
      try {
        window.turnstile.ready(() => {
          try {
            window.turnstile.render("#challenge", {
              sitekey: d.siteKey,
              callback: token => finish(token),
              "error-callback": () => { finish(""); return true; },
              "expired-callback": () => finish(""),
              "timeout-callback": () => finish("")
            });
          } catch (_) { finish(""); }
        });
      } catch (_) { finish(""); }
    };
    document.head.append(script);
  }
  window.addEventListener("message", receive);
  window.parent.postMessage({type:"scavium-captcha-ready"}, parentOrigin);
})();
