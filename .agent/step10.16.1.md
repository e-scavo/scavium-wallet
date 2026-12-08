# Phase 10 — impl16.1 — Diagnóstico de campañas Windows

**Base:** ZIP completo impl16 de Wallet. **Ámbito:** Faucet owner campaign diagnostics solo Wallet.

1. Conservar código de error y request ID del `ErrorEnvelope` Go, más estado y operación HTTP, sin copiar URL con firma.
2. Mostrar y copiar en My campaigns un reporte **exclusivamente de campos allowlisted**; las respuestas HTML/503 sin código deben quedar como desconocidas.
3. Mantener el challenge de un solo uso, ninguna repetición automática de GET/mutaciones y ninguna persistencia de pruebas/diagnósticos.
4. Cubrir por pruebas los dos códigos backend, 503 de proxy, timeout, excepciones de red y datos maliciosos que no deben filtrarse.
5. Ejecutar verificadores focalizados; entregar ZIP incremental, SHA256 y continuidad. Flutter Analyze y tests Dart a ejecutar por el operador en Windows.

Continuidad completa: `docs/phase10_impl16_1_campaign_diagnostics.md`.
