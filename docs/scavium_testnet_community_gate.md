# SCAVIUM — puerta de salida TESTNET para pruebas de la comunidad (punto 4)
Corte coordinado F6576 / W26.5.3 — 20/12/2026. **PREPARACIÓN, no autorización de publicación ni RC externo aprobado.**
La Wallet Phase 10 conserva su cierre. Contrato 6572 r2 congelado. Prioridad acordada: terminar esta puerta para iniciar pruebas de terceros; durante ese período avanzar con punto 5 (Mainnet, preparación independiente, no activar Mainnet). No confundir los puntos estratégicos 4/5 con los pasos numerados de la hoja de ruta histórica ni con RC4.

## 1. Orden de ejecución, una sola ronda coordinada
- Carril A (DEV Faucet): F-08, F-09, F-10/F-20. Normal, race, guard y staging; ejecutar en local, sin credenciales/productivo, sin filtrar tests, sin redeploy. Si un carril falla, conservar logs y ejecutar los independientes.
- Carril B (TESTNET operador): F-01..05 y F-07, sesión aislada según sección 3. F-06 requiere autorización económica separada o excepción explícita en acta F-11; **no** es PASS por haber pruebas sintéticas. No volver a intervenir SCPROV1/SCTEST1.
- Carril C (Wallet): reusar C-04..C-10 y candidato CI 26.5, validar bytes definitivos W-16/W-17 para plataformas a distribuir, respaldo/restore J-09. Si no se puede validar MSIX, excluir Windows del canal comunitario inicial sólo con decisión del operador; no excluirlo silenciosamente ni relajar trust. iOS permanece diferido. W-18 publicación/tag separado de distribución controlada.
- F-11: acta de cierre conjunto sólo después de los resultados anteriores y verificación de coherencia/dependencias. Acordar destinatarios, canal, cupos, ventana, monitorización y responsable de pausa. Un defecto P0/P1 bloquea el alcance afectado; no rebajar para cumplir fechas.

## 2. DEV Faucet — evidencia de RC4 (copiar/pegar en Bash)
Tras aplicar y verificar ambos deltas, desde la raíz Faucet:
```bash
python3 -B scripts/impl26/verify_impl26_delivery_6576.py
```
Si PASS, confirmar cambios del incremental y checkout Git limpio (commit local a main, sin tag; el staging identifica ese commit si está limpio). Ejecutar en sesión DEV dedicada, con Go compatible (go.mod 1.23.2 en ZIP), race tooling y nginx según tests existentes; sin GOFLAGS que filtren/inhiban tests. No usar VPS Faucet. Los siguientes comandos generan directorios distintos de evidencia, pueden ejecutarse uno por uno, incluso reanudar sólo el que falle. No lanzar normal y race a la vez en máquina limitada. Conservar código de salida, inventarios y logs.

```bash
EVID=$(mktemp -d "$HOME/scavium-rc6576.XXXXXXXX")
printf 'EVID=%s\n' "$EVID"
set -o pipefail
python3 -B scripts/impl26/run_go_integral_6569_7.py --timeout 1800s --package-parallelism 1 --output "$EVID/normal" 2>&1 | tee "$EVID/normal-console.log"
echo "NORMAL EXIT=${PIPESTATUS[0]}"
python3 -B scripts/impl26/run_go_integral_6569_7.py --race --timeout 1800s --package-parallelism 1 --output "$EVID/race" 2>&1 | tee "$EVID/race-console.log"
echo "RACE EXIT=${PIPESTATUS[0]}"
make check-canonicality 2>&1 | tee "$EVID/canonicality.log"
echo "CANONICALITY EXIT=${PIPESTATUS[0]}"
bash scripts/prepare-impl26-testnet-build-6576.sh "$EVID/candidate" 2>&1 | tee "$EVID/build.log"
echo "BUILD EXIT=${PIPESTATUS[0]}"
(cd "$EVID/candidate" && sha256sum -c SHA256SUMS)
```
El staging es local y no inicia binarios ni instala nada. El 6574 histórico comprueba sus documentos sellados y no debe reutilizarse directamente en 6576; no alterarlo. El nuevo staging preserva 17 binarios y flags, usa el sello 6576 y declara explícitamente la identidad Git si está limpia o la identidad de entrega sin afirmar commit. Registrar versión/build date, 18 entradas SHA (17 binarios + BUILD-INFO), salida de guard y summary.json **normal y race**. PASS exige runner status PASS, exit 0, inventario completo, sin skips, fallo ni timeout; no confundir con focal PASS. No enviar el directorio candidato/binarios/DB salvo pedido específico; enviar summaries y extractos sanitizados, con logs íntegros conservados localmente. Guardar ruta EVID para retomar la sesión. El build identificado no obliga a redeploy si el runtime desplegado sigue siendo el aceptado; cualquier desfase se evalúa en el acta.

## 3. RC1/RC2 — sesión única de operador en Wallet y administración
Precondiciones: fixture dedicado de TESTNET, owner autorizado A y cuenta B independiente de prueba, token/campaña de prueba deshabilitados y sin distribución. Si no hay recursos apropiados, parar y pedir plan de creación; no utilizar los pilotos históricos ni activar/financiar por conveniencia. Una ejecución correcta basta; ante resultado incierto recuperar primero por GET/journal/receipt, no repetir automáticamente. En todos los casos registrar UTC, plataforma, versión y hash de candidato si disponible, estado antes/después, versión/revisión y receipt/request ID sanitizados. No enviar secretos ni código de invitación.

| ID | Acciones mínimas | Evidencia de éxito |
|---|---|---|
| F-01 | Abrir editar metadata del token fixture; cancelar preview; volver a abrir y confirmar un cambio inocuo permitido sobre ese fixture | Cancelación sin mutación, versión anterior/nueva, receipt de PUT firmado, GET tras refrescar coincide; distribución permanece false |
| F-02 | Editar nombre/presupuesto/scope de borrador independiente; guardar y volver a consultar (public/invite/allowlist conforme a reglas de audiencia) | Cambios persistidos, CAS y receipt, ningún enable/depósito |
| F-03 | Crear invitación con límite bajo permitido y deshabilitarla | Límite configurado y persistido, revocación visible tras recarga; max uses/enforcement local, no consumir invitación ni claim |
| F-04 | Añadir cuenta de prueba a allowlist y quitarla | Ambas lecturas coinciden, no cambia distribución ni se modifica cuenta ajena |
| F-05 | Comparar discovery público y lecturas autenticadas A/B de fixture privado; B no tiene acceso de owner A | Sin detalles de membresía/invitación privada; negativas locales de escritura complementan la lectura real (no ejecutar mutación ajena) |
| F-07 | Sólo lecturas del estado existente SCPROV1 en Wallet y panel admin autorizado | Coincidencia de publicación/curaduría/control efectivo/hold heredado, resume_required y distribución false si se conserva estado histórico; si cambió legítimamente, registrar nuevo estado, no restaurar para fabricar coincidencia |
| F-06 | No ejecutar por defecto | PENDIENTE DE DECISIÓN; aceptar excepción por evidencia sintética + créditos históricos o autorizar fixture independiente con plan económico específico |

Si el navegador bloquea al perder foco, no desactivar lock. Un reporte de texto sanitizado es suficiente; no pedir capturas de cada paso. No requiere probar nuevamente transferencias MAX, reclamo original, reactivaciones, CORS o curaduría ya aceptados.

## 4. Wallet — candidato e instalación
Candidato CI manual run 50526299410, versión 0.2.3+2, ZIP SHA256 aab16d0eb9cab88d8b3fd8f66dd52508bde32103752553592eb9bb7cca676885. Es el candidato histórico 26.5 aceptado para integridad y Linux, no un candidato nuevo construido en este corte. Si se usa otro candidato, actualizar todos los hashes de referencia y repetir checks de bytes exactos. Confirmar mismo código runtime, configuración TESTNET y origen Web permitido; no hacer rebuild por docs únicamente. CI manual no publica. Ejecutar en PowerShell (ajustar sólo ruta del ZIP, elegir carpeta de extracción nueva):
```powershell
$zip = "$env:USERPROFILE\Downloads\scavium-wallet-verified-draft-candidate-26.5.zip"
$expected = "aab16d0eb9cab88d8b3fd8f66dd52508bde32103752553592eb9bb7cca676885"
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $expected) { throw "SHA256 mismatch" }
$candidate = Join-Path $env:TEMP ("scavium-wallet-rc-" + [guid]::NewGuid())
Expand-Archive -LiteralPath $zip -DestinationPath $candidate
python tool/release_assets_26_5.py verify --directory "$candidate" --version "0.2.3+2"
if ($LASTEXITCODE -ne 0) { throw "Integrity verification failed" }
$apk = Join-Path $candidate "scavium_wallet-0.2.3+2-android-apk.apk"
$aab = Join-Path $candidate "scavium_wallet-0.2.3+2-android-bundle.aab"
$msix = Join-Path $candidate "scavium_wallet-0.2.3+2-windows.msix"
Get-FileHash -LiteralPath $apk,$aab,$msix -Algorithm SHA256
$apkSigner = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" -Filter apksigner.bat -Recurse -File | Sort-Object FullName -Descending | Select-Object -First 1
if (-not $apkSigner) { throw "apksigner not found" }
& $apkSigner.FullName verify --verbose --print-certs "$apk"
Write-Host "APK EXIT: $LASTEXITCODE"
jarsigner -verify -verbose -certs "$aab"
Write-Host "AAB EXIT: $LASTEXITCODE"
keytool -printcert -jarfile "$aab"
Write-Host "AAB CERT EXIT: $LASTEXITCODE"
$signTool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin" -Filter signtool.exe -Recurse -File | Where-Object { $_.Directory.Name -eq "x64" } | Sort-Object FullName -Descending | Select-Object -First 1
if (-not $signTool) { throw "signtool not found" }
& $signTool.FullName verify /pa /v "$msix"
Write-Host "MSIX EXIT: $LASTEXITCODE"
Get-AuthenticodeSignature -FilePath "$msix" | Format-List Status,StatusMessage
(Get-AuthenticodeSignature -FilePath "$msix").SignerCertificate | Format-List Subject,Issuer,Thumbprint,NotBefore,NotAfter
```
**No interpretar exit 0 de jarsigner no estricto como confianza:** verificar que JAR efectivamente firmado (no unsigned) y SHA256 del signer APK y AAB = 3f6f193361d15e169233af97a3a34609a6baf5f0f9bb2dad784a37b37dc3d1aa; guardar warnings. Cert MSIX autoemitido histórico esperado AB6C34C720320DDC815A19EA427CC9D56B7ED257 (SHA1); comparar certificado con original autorizado por el operador en equipo seguro y validar confianza apropiada en equipo destino; si exit 1/UnknownError no marcar PASS ni instalar raíces arbitrarias. No enviar PFX, contraseña, keystore ni clave. El operador puede elegir Web/Android/Linux primero; la atestación TESTNET controlada del MSIX anterior permanece, no es confianza pública.

Prueba exacto APK en dispositivo de prueba (no desinstalar única copia); AAB no es instalador directo, verificar firma y reservar para distribución correspondiente. MSIX únicamente después de verificar publisher/confianza. Linux DEB/portable ya aceptados en WSL con mismo candidato; si cambia byte o se amplía compatibilidad, verificar instalación y GUI de nuevo. Web servido por HTTPS autorizado con identificación de bundle/versión desplegada y sin relajar CORS; no incluir archivos privados ni depender de SDK local. En cada dispositivo candidato: respaldo cifrado validado con restore aislado en fixture, instalación/actualización no destructiva, unlock/restart, cadena TESTNET y lectura de saldo/catálogo; revisar/cancelar envío, sin nuevas transferencias como requisito. No prometer compatibilidad fuera de plataformas y versiones probadas.

## 5. J-09 — recuperación y soporte
Faucet: revisión de backup existente/consistente, restore aislado histórico 6558, binario anterior y plan Phase30 (scripts/scavium-faucet-backup.sh, scripts/scavium-faucet-restore.sh y scripts/migrate-scavium-faucet-phase30.sh); no ejecutar restauración en live por este checklist, nunca copiar SQLite activa o revertir tras commits económicos. Confirmar operador conoce ubicación segura, hash y procedimientos; conservar C-09. Wallet: crear respaldo cifrado y restaurarlo en instalación/entorno aislado de fixture, confirmar misma dirección y acceso sin mostrar PIN, seed, backup ni claves; no sobreescribir instalación activa. Revisión de actualización/rollback si corresponde, conservando datos. 
Comunidad: guía adjunta `scavium_testnet_tester_guide.md`, usar exclusivamente recursos TESTNET, reportar por canal que operador designe, detener y notificar P0/P1. No prometer a terceros uso instanciado hasta F-11. No publicar detalles internos de administración ni endpoints privados.

## 6. Acta F-11 — plantilla (inicialmente NO APROBADA)
Fecha/UTC: ___; operador responsable: ___; identidad Faucet DEV y desplegada (version/hash/commit real o sello): ___; Wallet exacta (CI/bundle hashes): ___; ventana/canal/cupos: ___.
| Evidencia | Criterio | Resultado a completar |
|---|---|---|
| RC0 / C-01,C-02,C-09 | Histórico aceptado, comprobar alcance vigente, sin replay | HISTÓRICO; vigencia a confirmar |
| RC1 F-01..05 | Receipts/lecturas y privacidad de fixture | PENDIENTE |
| RC1 F-06 | Excepción firmada operador o nueva prueba autorizada | PENDIENTE |
| RC2 F-07/C-03 | Coherencia lectura y roles aceptados | PENDIENTE |
| RC3 C-04,C-05,C-08,C-10 | Runtime aceptado históricamente; verificar exactitud de canal | HISTÓRICO; alcance candidato a confirmar |
| RC4 F-08, F-09 | summary normal y race independientes PASS sin skips | PENDIENTE |
| RC4 F-10/F-20 | guard, 17 binarios, hashes/identidad BUILD-INFO | PENDIENTE |
| W-16/W-17 | Exactos artefactos, identidad, trust, dispositivo o exclusión explícita del canal | PENDIENTE |
| J-09 | Guía, backup/restore y rollback seguros | PENDIENTE |
| W-18 | Modalidad acceso y autorización expresa (tag/publicación sólo si se aprueba) | PENDIENTE |
| P0/P1 | Ninguno abierto en alcance autorizado; detención si se detecta | A REVISAR |
| F-11 | Dictamen, referencias a evidencias, excepciones/diferidos, responsable | NO APROBADA |

No marcar pruebas diferidas PASS. Estado externo final: ___ (NO APROBADA hasta decisión explícita). Punto 5: ver J-02/F-14..16 y backlog; iniciar preparación coordinada durante pilotaje comunitario autorizado, no habilitar Mainnet. No nueva versión/tag/deploy por este corte.


## Adenda vigente 6579 / 26.5.4
Consultar primero `docs/scavium_testnet_rc_evidence_6579.md` y registro r3. Fixture ya preparado, F-02 persistencia confirmada; F-03/04 historial reportado y F-05 lecturas aceptadas; F-06 excepción TESTNET aprobada, no recarga adicional; F-07 falta admin; F-08 INCOMPLETE, F-09 FAIL, F-10 PASS histórico. No ejecutar nuevamente suites generales ni operaciones ya aceptadas por seguir el runbook histórico. Los criterios de salida estricta no se rebajan. F-11 NO APROBADA.


## Adenda vigente 6580 / 26.5.5
Leer primero `docs/scavium_testnet_rc_evidence_6580.md` y registro r4. La evidencia F-01/F-02/F-07 adicional no implica cierre de criterios no observados. W-18 automatización implementada offline; manual CI solamente candidato, push nuevo tag autorizado publica automáticamente prerelease TESTNET tras firmas, integridad y descarga de borrador. No tag hasta F-11. No reiniciar integrales.


## Adenda 6581 / 26.5.6
CI #12 falló en verificadores después de compilar. Ver acta 6581 y registro r5; repetir únicamente workflow manual tras aplicar. No tag hasta F-11. No aprobar por tests de fixture.


## Adenda 6582 / 26.5.7
Leer primero docs/scavium_testnet_rc_evidence_6582.md y registro r6. CI manual run 50689521924 PASS y publicación omitida; candidato SHA256 1e9d8b91f8553f7a6555eae281b389bdb91021e916ff4dceab9ebafa67e43f95. Usar verificador exacto nuevo, no repetir CI ni transferencia. J-09 local focal PASS, confirmación operativa pendiente. F-08 INCOMPLETE, F-09 FAIL, F-11 NO APROBADA. Los requisitos del acta original no se modifican. Se corrige ubicación real de cinco docs compartidos Faucet; no borrar ni sustituir preimágenes.


## Adenda 6583 / 26.5.8

F-08, autorización del primer canal comunitario y confirmación J-09 se consultaron separadamente; no inferir aceptación por silencio. F-09 y comprobación independiente ZIP candidato diferidas sin bloqueo TESTNET, no PASS. Propuesta de acceso restringido Web TESTNET, ya aceptada históricamente; no abrir acceso externo hasta decisión expresa y confirmar identidad actual, respaldo, ventana/cupos, soporte y ausencia de P0/P1. Instaladores y publicación de tags quedan fuera de ese primer alcance provisional. F-11: NO APROBADA todavía; autorización del canal y preflight operativo pendientes. Ver docs/scavium_testnet_rc_evidence_6583.md. Las demás condiciones siguen vigentes; no repetir integrales ni crear tags por este corte.


## Adenda 6584 / 26.5.9 — publicación y piloto
Consultar primero acta 6584 y registro r8. W-18 CLOSED (prerelease visible v0.2.4, 0.2.4+2, Windows/Android/Linux). Web ya aceptada. Operador autoriza continuar piloto TESTNET con los canales publicados; no certificar F-08/F-09/J-09 ni confianza pública, respetar avisos del instalador y recursos TESTNET. No repetir integrales ni economía por este corte. Punto 5 activo en paralelo, docs/scavium_mainnet_readiness_6584.md. La plantilla histórica conserva sus requisitos para certificación completa, no extrapolar excepciones a Mainnet.


## Adenda 6585 / 26.5.10
Conservar alcance y limitaciones del piloto 6584; sin cambios de release, sin nuevas pruebas operativas, ni aprobación de Mainnet. Ver docs/scavium_mainnet_readiness_6585.md.


## Adenda 6586 / 26.5.11
No se cambia alcance TESTNET ni evidencia de publicación. Preparación offline de Mainnet no implica aceptación real.


## Adenda 6587 / 26.5.12
F-15: frontera local efectiva integrada en el sender productivo; no aceptación distribuida. F-14, F-16 y J-02 conservan pendientes reales. Piloto TESTNET 6584 y Phase10 sin reapertura. Los diferimientos TESTNET no equivalen a aceptación Mainnet.


## Adenda 6588 / 26.5.13
F-14 cotejo criptográfico antes/después, F-16 capturador RPC de sólo lectura, J-02 cotejo de identidad y originales; no aceptación real. F-15 conserva frontera local 6587. Piloto TESTNET y Phase10 sin reapertura. Los diferimientos TESTNET no equivalen a aceptación Mainnet.
