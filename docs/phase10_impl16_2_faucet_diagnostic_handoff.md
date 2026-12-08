# SCAVIUM Faucet Impl26 PhaseX — Handoff Wallet: 503 intermitente en GET campaigns

**Fecha de la prueba real:** 2026-12-08 UTC. **Fuente:** SCAVIUM Wallet Phase 10 impl16.1, Windows Desktop, contra Faucet Testnet. Esta nota no modifica Faucet y no incorpora firmas, desafíos ni URL de autenticación.

## Evidencia operativa (no sustituye acceso a logs del VPS)

- Petición: `GET /api/v1/wallet/campaigns`, con desafío nuevo y firma de Wallet por intento.
- 1.er intento: `2026-12-08T23:03:05.165230Z`, **HTTP 503**, `code=wallet_proof_unavailable`, `request_id=fd93cad2a751a4e199959246fcca1a92`.
- 2.º intento: pantalla de Wallet sin error y sin campañas; probablemente HTTP 200 con 0 filas, pero **no hay comprobación HTTP independiente** de ese intento.
- 3.er intento: `2026-12-08T23:04:35.719235Z`, **HTTP 503**, `code=wallet_proof_unavailable`, `request_id=9c71c9acbef02ea72201942654a0aa49`.
- El propietario tiene SCTEST1 desplegado, registrado, aprobado y listado; la consulta de campañas todavía falla de forma intermitente.

## Cruce de código en fuente Faucet 6558

`cmd/scavium-faucet/internal/httpapi/handler.go`, `handleWalletOwnerCampaigns`:
1. El `GET` valida `owner_address`, `wallet_challenge_id`, `wallet_signature`, paginación y origen.
2. Invoca `verifyWalletOwnerProof(w,r,read,owner,challengeID,signature)` antes de `ListOwnerCampaigns`.
3. `verifyWalletOwnerProof` responde `wallet_proof_unavailable`/503 si el servicio `read` carece de interfaz `walletProofVerifier` o si `VerifyWalletProof` devuelve un error **distinto** de rechazo/invalidación de challenge.
4. Un rechazo reconocido de firma/desafío devuelve `invalid_wallet_proof`/401. Un fallo de `ListOwnerCampaigns` habría devuelto `owner_campaigns_unavailable`/503, **no es el código observado**.

En `cmd/scavium-faucet/internal/faucet/persistent_service.go`:
- `verifyClaimWalletProof` hace `GetWalletChallenge` en el store y valida la firma.
- `VerifyWalletProof` después consume el desafío mediante `ConsumeWalletChallenge`.
- Errores inesperados del store, contexto cancelado o ausencia de la interfaz de almacenamiento pueden llegar a 503.
- **No está demostrada** la causa exacta: verificar logs, interfaz/instancia de servicio, fallo de consultas/consumo SQLite, `SQLITE_BUSY`, cancelación/timeout y contexto de la petición. El segundo intento aparentemente exitoso hace menos probable la ausencia permanente de una interfaz, pero no la descarta en presencia de múltiples instancias o adaptadores.

## Investigación recomendada en el chat Faucet

1. Correlacionar exactamente los dos `request_id` anteriores en el servicio/proxy entre `23:02:30` y `23:05:15` UTC del 8 de diciembre de 2026.
2. Determinar si el 503 ocurre durante la obtención o el **consumo** del challenge, y distinguir SQL ocupado/bloqueado, error de conexión, timeout/cancelación o interfaz no disponible, mediante diagnóstico **sanitizado y acotado** del lado del servidor.
3. Asegurar que errores de validación reconocidos sigan dando 401 y los de infraestructura 503. No relajar autenticación, no reutilizar challenges consumidos, no registrar valores de `wallet_signature`, `wallet_challenge_id` ni URL de GET.
4. Probar de forma focalizada carga normal, intermitencia de store/cancelación y recuperación sin reenvíos automáticos. Mantener el backend y Wallet en repositorios separados.
5. Después del 200 estable, probar creación de campaña de propietario para `sctest1` con presupuesto de prueba y configuración segura; financiación/transferencias ERC-20 requieren autorización operacional independiente.

## Límites / no acciones

No volver a registrar SCTEST1, no desplegar otro token, no crear campañas para diagnosticar solo el GET, no compartir parámetros de consulta ni volcados de requests completos. La Wallet impl16.1 guarda exclusivamente método, ruta sin query, `request_id`, código de backend y estado HTTP. El correctivo impl16.2 es **solo verificador y documentación**, sin cambios al envío ni al protocolo de prueba.
