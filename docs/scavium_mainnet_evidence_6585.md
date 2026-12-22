# Acta coordinada — Faucet 6585 / Wallet 26.5.10 — 21/12/2026

## Bases y alcance
Operador: Wallet 26.5.9 PASS 21 entradas; Faucet 6584 PASS 29 entradas, sellos anteriores incluidos. Wallet ZIP completo recibido SHA256 dc9e668ea1fd059890431596d8f26ee48345771cbf7807ec830f646b9cdbbec7; Faucet reconstrucción acumulada previa 6584 a partir de ZIP completo 6582 y deltas 6583/6584, último delta SHA256 68f031a9b68f000e312122cf0fa37c1a3460a86c6e74601a4832a2c9bb60fa41. Verificadores de base ejecutados; no acceso a un ZIP completo 6584 nuevo, no inferir cambios locales no aportados.

Phase10 cerrada. Publicación v0.2.4 TESTNET ya documentada en 6584, no se vuelve a publicar. W-18.V implementado 26.5.9: pendiente CI en siguiente tag autorizado por operador. Este corte no toca workflow, build, firma, pubspec, código Wallet, servicios Faucet, base de datos, APIs, ni contrato congelado 6572 r2. F-08/F-09/J-09 y confianza pública mantienen sus límites TESTNET; no declarar PASS adicional. No se repiten integrales.

## Punto 5: avance real
- F-14: herramienta offline custodyproof, reto Ed25519 de ensayo con dominio separado, dos claves distintas, pin independiente, nonce aleatorio y expiración. Resultado criptográfico condicionado, no firma de revocación ni prueba de organización física. Faltan operadores, hardware/identidad, roles y recuperación real.
- F-16: modo Mainnet adicional de qbftproof, identidad y checkpoint aprobados externamente, dos snapshots, quorum criptográfico, rechazo de TESTNET y preservación de modo histórico. No acredita por sí solo autoridad histórica, origen de RPC ni independencia. Falta identidad operativa, evidencia de autoridad y snapshots reales.
- J-02: workspace privado de expedientes offline con identidad calculada de bytes, aliases separados, hashes, importación de revisión humana de criterio completo, no promoción automática de subpruebas; no concede PASS de gate. F-15 sigue bloqueado por segunda VPS Faucet y ensayo HA real.
- Pruebas focales de Go y Python, negativas y regresiones históricas, con fixtures sintéticos exclusivamente. Ver log de entrega; no evidencia de Mainnet real. Los instrumentos en scripts/impl26 no son código productivo del servicio.
- X.5 histórico 82% / 18%, Phase10 100% del alcance acordado. Mainnet 0/4 gates certificados; sin ponderación nueva aprobada. No confundir avance de herramientas con certificación.
