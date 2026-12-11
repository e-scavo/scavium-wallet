# Phase 10 impl22 — Faucet claim admission 6567

Base única: `scavium-wallet-impl21.3.1.implementado.zip` SHA256 `5e88702ae3eda769c485b77d62929750a54c6eaf8a2af2c6572390650ce31cc7`. Contrato: Faucet 6567 ZIP SHA256 `5714a0af050199b13b78749a5060c5e449fe74c83e803a069144ce0730e76604`, `SCAVIUM_Faucet_Impl26_WALLET_CLAIM_ADMISSION_Corte6567.md` y `SCAVIUM_Faucet_Impl26_HANDOFF_Corte6567.md`.

1. Interpretar config 6567 estrictamente. Nativo con capacidad anunciada y prueba activa: `admission_mode=wallet_proof`, sin CAPTCHA. Web nunca solicita este modo. Config desconocida/error bloquea. Instancias históricas con CAPTCHA explícitamente desactivado mantienen modo anterior firmado; Web conserva entrada histórica CAPTCHA, no integra un solver nuevo.
2. Revalidar red, catálogo, campaña, identidad y modalidad antes de revisión, después del consentimiento y antes del POST. Challenge nuevo, firma exacta del receptor, no headers de plataforma ni claves administrativas.
3. Persistir la intención y clave original antes del POST. Ante incertidumbre, impedir nueva intención incluso tras reinicio; recuperación manual por misma clave y digest coincidente, con nueva revisión. Un rechazo posterior no resuelve el POST anterior. Registrar respuesta reconocida, no tratar HTTP 202 como pago.
4. Diagnóstico seguro HTTP/código/request ID/UTC; respetar Retry-After de challenge, sin reintentos automáticos en modalidad firmada. Preservar todos los journals financieros existentes.
5. Ejecutar validación offline fijada, verificación estructural y focal Faucet. No ejecutar claims, transferencias, acreditaciones, activación o cambios de configuración en TESTNET/Mainnet.
