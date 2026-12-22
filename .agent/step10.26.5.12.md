# Acta coordinada — Faucet 6587 / Wallet 26.5.12 — 22/12/2026

## Bases y alcance
Faucet 6586 SHA256 123164ed247d27a9ee8a1b13b126d18d329bee1281818a51a0dc6cbe80605309; Wallet 26.5.11 SHA256 167847348abfae0486a0826cdfc82921c419c4c8bef5b5397fef9d6c85e1f64f. Operador aporta ambos sellos PASS (39 y 17 entradas). Verificación interna de bases y paridad compartida. Cambio Go limitado al sender local y su integración app; Wallet sólo continuidad documental. Contrato 6572 r2, dependencias, históricos y publicación intactos. Sin cambio de alcance del piloto TESTNET ni aprobación Mainnet.

## Resultado funcional F-15
- Reutiliza los dos flocks existentes (identidad signer y DB) y el inode de DB ya fijado por app; comprueba dentro de sendMu en entrada, antes de firmar, antes de persistir, después de persistir, inmediatamente antes de RPC después de reservar el marcador durable, después de RPC y al terminar su ventana.
- Configuración congelada tras el primer intento. El modo de frontera productiva exige journal con autorización y marcador durable, y nonce pending. Ante identidad perdida, latch fail-stop; antes de persistir se libera reserva no transmitida, después no se reutiliza el nonce ni se limpia el marcador ante pérdida de identidad. Si RPC ya ingresó, resultado incierto: no afirmar que no se transmitió. Reanudación sólo vía recuperación/reconciliación vigente; no repetir pago.
- Cobertura focalizada: pérdida inyectada en cada frontera, caso sano, guard ausente, journal incompleto, cancelación después del marcador, locks e inode reemplazados en filesystem Linux temporal. Regresiones focales de sender y bloqueo. Log externo detalla comandos y resultados reales. No DB, firma operativa ni RPC real.
- Límite: los checks locales son observaciones puntuales, no un fence atómico con RPC ni exclusión entre hosts; un proceso cooperativo no debe borrar locks, mover DB, restaurar backup o compartir signer fuera de la autoridad vigente. Modelo witness 6586 no sustituye arquitectura distribuida. F-15 sigue BLOQUEADO para aceptación Mainnet. No despliegue.

## Estado
F-14 / F-16 herramientas 6586 conservadas, pendientes de autoridades/custodios y red objetivo; J-02 pendiente de expediente, revisión y decisión humana; F-15 avanza en código local, 0/4 gates Mainnet certificados. X.5 histórico 82/18; Phase10 100% alcance cerrado; no nueva ponderación. F-08 INCOMPLETE (skip nginx), F-09 FAIL diferido TESTNET; no repetir integrales por este corte ni declarar PASS adicional. 
# Mainnet — priorización y límites, corte 6587
Complementa 6584–6586. No autoriza cambios de topología, claves, economía, despliegue ni publicación.

## Bloqueantes para autorización Mainnet (no para continuar desarrollo)
- F-14: custodia independiente, promoción/revocación, recuperación real, actas/revisión.
- F-15: autoridad consistente y fencing de efectos externos; decidir arquitectura de failover con segunda VPS, replicación, stale writer/particiones, prueba de recuperación y reconciliación; frontera local implementada 6587 no prueba distribuida.
- F-16: identidad de red objetivo, autoridad histórica y continuidad/finalidad por fuentes independientes, reconsulta real.
- F-08/F-09: cerrar evidencia normal (skip nginx) y diagnóstico race no concluida; excepción de piloto no extrapolable a Mainnet. F-13/J-09: comprobar recuperación operativa cuando gate lo requiera; no recertificar por ensayo local. J-02: integrar expediente, economía, trust de distribución aplicable y autorización humana; no activar automáticamente.

## No bloqueantes del piloto TESTNET autorizado 6584
- F-01..07: completar evidencia faltante, no repetir flujos live aceptados; F-06 excepción TESTNET recarga SCV adicional. F-11 evidencia parcial, no certificación integral.
- F-12: migración legacy histórica no aplicable (primera instalación); F-17/F-18 bloqueados por fuentes históricas faltantes, no inventar ni regenerar evidencia. F-19..25: observaciones, metadata/logging/UX bajo prioridad; elevar cualquier pérdida, duplicación, corrupción o autorización insegura a bloqueo P0/P1. F-27 ponderación nueva sólo con denominador aprobado.
- W-01..04: evidencia web/tx/dispositivo e iOS; W-05..09 mantenimiento CI/SDK; W-10/11/14 Linux; W-15..17 confianza y smoke de artefacto exacto, W-20 hardening, W-18.V validación automatización siguiente tag cuando corresponda. Ninguno reabre Phase10. Confianza pública MSIX no certificada, Android evidencia histórica no equivale al nuevo instalador.
- F-26, W-12/13/19, J-01/03..08: alcance futuro si se aprueba; J-06 arquitectura de HA antes de certificar F-15, sin exigir tecnologías concretas sin decisión.

## Operación
Aplicar delta en DEV, verificar ambos sellos, ejecutar sólo focales opcionales en Faucet. Si se observa error de identidad local del sender, detener intentos y preservar DB, marker, lock y evidencia; no borrar archivos ni forzar recuperación. Antes de reactivar seguir runbooks de recuperación ya vigentes con identidad y evidencia canónica; no modificar la VPS por este corte. La frontera no puede impedir un envío que ya entró al RPC ni reemplaza una autoridad distribuida. F-14/F-16/J-02 siguen procedimientos 6585/6586. 
## Corte 26.5.12 — 22/12/2026
Sólo documentación coordinada con 6587. Copiar raíz scavium-wallet.
```powershell
python -B tool/verify_delivery_26_5_12.py
```
No recompilar, ni publicar, ni crear tag por este corte. F-15: frontera local efectiva integrada en el sender productivo; no aceptación distribuida. F-14, F-16 y J-02 conservan pendientes reales. Piloto TESTNET 6584 y Phase10 sin reapertura.
