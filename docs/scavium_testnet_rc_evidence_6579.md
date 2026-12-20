# Acta de avance operativo — F6579 / W26.5.4 (20/12/2026)
**Punto 4 en preparación. F-11 NO APROBADA. Phase 10 cerrada; no cambio funcional, tags, deploy, distribución ni operaciones económicas autorizadas.** Contrato 6572 r2 congelado. La revisión documental no es una nueva certificación runtime.

## Evidencia recibida y alcance
Operador aportó capturas, logs y confirmaciones de pruebas realizadas el 20/12/2026. Se distingue reporte del operador, observación en pantalla, referencia histórica y falta de prueba. No copiar a los repositorios capturas con datos de cuentas, códigos, proof ni credenciales. Los SHA256 de capturas conservadas en la conversación identifican la fuente, no autentican la ejecución.

| ID | Resultado observado / reportado | Disposición |
|---|---|---|
| F-01 | Fixture RC-FIXTURE-6578 (SCRCF78) creado; registro aprobado verified_owner_onchain; listado provisional, published true y distribution false. Alta no equivale a edición de metadata. | Falta una edición inocua con cancel/confirm/lectura. |
| F-02 | Review campaign_update con versión esperada y enabled false; formulario reabierto RC Fixture 6578 - Public, scope Public, budget 3000000000000000000 (3 tokens de 18 decimales). Operador confirma explícitamente persistencia. | PASS funcional del operador. No repetir; referencia final CAS/receipt si disponible, no afirmar receipt visto. |
| F-03 | Capturas Load/Create invitation y max uses 1. Operador informa prueba anterior satisfactoria. | Evidencia histórica reportada, no nueva prueba de revocación persistida. |
| F-04 | Capturas Load/Add allowlist. Operador informa prueba anterior satisfactoria. | Evidencia histórica reportada, no nueva prueba de add/remove persistidos. |
| F-05 | Owner A ve borradores public/invite/allowlist; B no tiene campañas; discovery muestra únicamente borrador público deshabilitado, selector no habilitado. | PASS funcional lectura. No prueba negativa de escritura live; recuperar evidencia local ya existente. |
| F-06 | Operador acepta diferir recarga SCV adicional y confirma funcionalidad. | Excepción TESTNET, no PASS de recarga real adicional; mantener pruebas históricas. |
| F-07 | SCPROV1 curated/published true, distribution false y resume_required en Wallet. | Contraste Wallet/admin incompleto, sólo lectura pendiente. |
| F-08 | 4627 PASS de 4628 top-level, 1 skip TestPX51Nginx5533RealSingleHopAndAdminRoles, exit 0. | INCOMPLETE. |
| F-09 | 2548 PASS de 2549 completas / 4628 esperadas, 2079 sin completar, 1 skip, exit 1, 2082 problemas; sin FAIL individual reportado. | FAIL, motivo no demostrado; diagnóstico existente, no repetir suite por corte. |
| F-10 | Operador guard PASS 323 archivos/50 paquetes, 17 binarios y 18 checksums del candidato 6576. | PASS en alcance histórico. |
| W-16 | MSIX autoemitido TESTNET previamente aceptado por operador; SignTool anterior exit 1, confianza no certificada. | Resolver confianza exacta candidato 26.5 en destino o exclusión expresa de Windows inicialmente. |
| W-17 | Android funcional y firma 26.4.2 histórica; candidato 26.5 integridad verificada. | Firma APK/AAB exactos 26.5 y smoke del APK pendiente. |
| J-09 | Recuperación Faucet previa aceptada; nueva coordinación requiere identidad backup/rollback y restore Wallet aislado. | Pendiente. No restaurar VPS ni importar sobre única wallet. |
| W-18 / F-11 | No publicación ni autorización piloto externo. | Canal, plataforma, cupos, ventana, soporte, pausa, acta final. |

Se reportó diagnóstico client_error/no_http_response y el operador atribuye intermitencia a VPS/discos; los logs aportados muestran challenge 201, intent 201, campaign_create 201, campaigns GET 200. No se establece causalidad desde dichos datos; no intervenir runtime por hipótesis. Mantener observación F-21/F-22/F-23; escalar si aparece evidencia de pérdida, doble pago, bypass u otro P0/P1. Error inicial de unidades del operador corregido a 3 tokens, sin activación.

## Próxima sesión: completar sólo brechas
1. F-01: My Faucet > My tokens > Load my tokens > Edit description / site / visibility en RC-FIXTURE-6578 (no SCPROV1/SCTEST1). Registrar descripción actual/estado; cambiar sólo descripción, revisar y cancelar, verificar que no cambió; reabrir, confirmar una vez, recargar y verificar descripción nueva y distribución false. Si se pierde respuesta, consultar journal/GET, no firmar otra vez a ciegas. Reporte de texto suficiente; receipt/request ID sanitizado si disponible.
2. F-07: panel admin autorizado, consultar token SCPROV1 y campaña scprov1-pilot-1, comparar curated, published, distribution, resume_required y hold/control efectivo donde visible. Sólo leer, no activar ni restaurar estados. F-02..06 no se vuelven a ejecutar. Referencias históricas F-03/04/05 y receipt F-02 si ya disponibles; si no, resolver explícitamente su alcance en F-11, no declarar PASS estricto por silencio.
3. En paralelo W-16/17/J-09: seguir sección 4/5 del gate original sobre ZIP CI 50526299410, SHA256 aab16d0eb9cab88d8b3fd8f66dd52508bde32103752553592eb9bb7cca676885; integridad y Linux ya aceptados, no repetir por docs. No generar nuevo build ni tag. Recomendación Web/Android/Linux inicial, Windows sólo si verifica confianza o se acuerda excluir; operador define alcance. Backup cifrado restore aislado, respaldo/rollback Faucet con evidencia histórica y fecha. No compartir secrets.
4. Carril DEV: leer únicamente logs existentes, sin ejecutar Go nuevamente: `python3 -B scripts/impl26/diagnose_go_integral_6576_1.py "$HOME/scavium-rc6576.2.JmhMSZAy/race"`. Reportar paquete/marcador sanitizado y exit. El skip nginx no explica por sí solo el FAIL race. No modificar _test por hipótesis, ni bajar criterios. F-08/09 siguen abiertos para la salida estricta.
5. Completar F-11 con evaluación explícita de todos los gaps, P0/P1, hashes, alcance y autorización del operador. No entregar a terceros antes de esa decisión. Punto 5 avanza durante piloto autorizado, no activa Mainnet.

## Progreso
Wallet Phase10: 100% alcance cerrado; Faucet X.5: 82%/18% histórico sin ponderación nueva. El cierre de F-10 y avances de aceptación no producen porcentaje matemático nuevo. RC externo no certificado.

## Referencias de capturas (SHA256 de archivos recibidos)

| Captura | Alcance | SHA256 |
|---|---|---|
| image(20261220-195537).webp | F-01 fixture | fca25fbd5950c2d5496a4cc9cf06f214482446b9ddb90bc5f91b4690a7c9199a |
| image(20261220-195645).webp | F-01 registro | 257aded0279ea7fe4b102492e458726bf7bca5cb1075486621267046a0a000d0 |
| image(20261220-195750).webp | F-01 catálogo owner / F-07 Wallet | af7167d635336ea33b9dd0674a38c2e1759b3fd1baf3dfaf72729a5a604758ce |
| image(20261220-203333).webp | F-02 revisión | 42d5248977cdcd419174aa376a80cb642f78f9f15d6163606b3d2cf4055f5b87 |
| image(20261220-204135).webp | F-02 persistencia reportada | ec44e11bd5970616b15f87edce6b6258bd5aa4ab64f182c054b5b924ce944826 |
| image(20261220-203443).webp | F-03 lectura | c465b9c84cd393e50035c7cc63b4a0ca316340fbfb0ab444e87d5fffce55cf4b |
| image(20261220-203449).webp | F-03 formulario | 489f46532482ab4c56be438bcd962d6c5dce88d63caa2ec543c2b5069492a64e |
| image(20261220-203509).webp | F-04 lectura | 64e54d27727044d3df7b1af3572e5b649b77b8bd05bde428ea427ef42e8686db |
| image(20261220-203516).webp | F-04 formulario | 6f88ebc9e905ff02a710fe3c0576c8825b0e3d97e38b3b88af0afb3c311ff812 |
| image(20261220-203713).webp | F-05 owner A | b224afb39cf34278950f3f06c88f5c9210b392ed4eeccb907a4f653aec7aaaa9 |
| image(20261220-203738).webp | F-05 cuenta B | f7f38b1bc98331ae3a8493186c4b36b643b8de4d5ab25a997dcb9debbc578798 |
| image(20261220-203806).webp | F-05 selector | b4f4243163e39888c5a37d962d8c99b38c7cdd04c6d4428beb718d54ef648915 |
| image(20261220-203820).webp | F-05 discovery / F-07 | fa6ac08aa15af8b0a3188721f5e505ef22ad9b8f7b86b925bbf4b54e990dbade |
| image(20261220-203841).webp | F-05 público deshabilitado | 660b0a220ca8be3ba549936999c834658111dd46a03dd67643a7263438632d02 |
