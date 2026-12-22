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
