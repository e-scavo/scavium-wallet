# Preparación Mainnet — J-02 / F-14..16 — corte 6584

No se configura una red, publica una release Mainnet, mueve fondos ni cambia el contrato 6572 r2. El cierre TESTNET no sustituye estos gates. Política histórica: SCAVIUM_Faucet_Impl26_POLITICA_CIERRE_TESTNET_MAINNET_Corte6552.json (Faucet).

## Secuencia de ejecución
1. F-14 — asignar dos custodios reales, hardware separado, responsables admin/operator/viewer y cambio/revocación bajo aprobación. Reutilizar prueba dual maintenance/approver-rollover y runbook PX5.3 corte 6442; ensayo de recuperación de clave con fixture, nunca exportar clave real. Recopilar constancias de diseño, dual-proof y recuperación, no archivos de claves.
2. F-15 — segunda VPS Faucet real e independiente. Antes de failover diseñar exclusión de escritor/fencing, réplica consistente, reservas, journal, reconcilio RPC y plan de parada. Ensayar con entorno aislado/fixture, pérdida de host, restauración y verificación de no doble pago; usar verify_px54_failover_evidence_6535.py para subcriterio offline y rehearse_rc_snapshot_6583.py para subcriterio backup vigente. No promover ni restaurar live por instrucciones de este documento. Separar logs de broadcast y receipts que el verificador offline no acredita.
3. F-16 — registrar autoridad/quorum de validadores y administración independiente de dos RPC de red objetivo, comprobar canonical hash y finalidad, reservar evidencia original verificable. Los instrumentos 6549/6557 están vinculados a anchor TESTNET histórico; NO sustituir constantes ni reutilizar PASS TESTNET como Mainnet. Preparar verificación específica para la identidad real cuando se autorice.
4. J-02 — cerrar evidencia financiera y de seguridad, normal/race sin skips, trust de distribución y revisión humana; continuar sólo cuando F-14/15/16 estén aceptados. No reutilizar release TESTNET.

## Intake privado offline
Comandos opcionales de preparación (no ejecución remota, no requisito para usar piloto):

    umask 077
    D=$(mktemp -d)
    python3 -B scripts/impl26/review_mainnet_readiness_6584.py --template > "$D/dossier.json"
    python3 -B scripts/impl26/review_mainnet_readiness_6584.py --review "$D/dossier.json"

Plantilla vacía devuelve BLOCKED (exit 2); datos invalidos exit 1; dossier completo AWAITING_HUMAN_REVIEW (exit 3). Ninguna revisión retorna éxito de certificación. Los aliases son seudónimos sin IP ni nombres de personas. El dossier y los comprobantes JSON deben ser privados (0600), en carpeta offline, sin enlaces ni claves, no adjuntar al repositorio. La identidad debe corresponder a cadena objetivo (chain_id distinto de TESTNET), SHA256 de identidad de genesis, binario Faucet y manifiesto Wallet identificados por el operador. No inventar chain ID ni usar placeholders como si fueran evidencia.

Cada criterio de la plantilla apunta a un JSON privado con campos exactos: criterion (ID de criterio), network (MAINNET), identity (el mismo objeto identity del dossier), result (PASS), original_report_sha256 (hash del reporte original). El registro del dossier para ese criterio contiene file (nombre simple .json), sha256 del comprobante e identity idéntico. Crear comprobante sólo después de verificar el informe original por el responsable; evidencia original conserva custodia privada. El script comprueba la estructura y hashes de comprobantes, NO abre los originales, NO valida firmas de la atestación, NO verifica que aliases correspondan a actores físicos diferentes. La revisión humana deberá cotejar originales, versiones, ventana, permisos, resultado legítimo y ausencia de replay. Nunca se genera PASS de gate mediante template/fixtures.

## Dependencias
F-14 operador/custodios; F-15 segunda VPS y laboratorio aislado; F-16 identidad operacional/red/autoridad; J-02 pruebas y aceptación de ambos repos. No bloquear TESTNET por dependencias Mainnet. Porcentajes congelados en X.5 hasta nueva ponderación aprobada.
