# SCAVIUM Wallet — ZIP limpio

Instalar todos los archivos de esta entrega en `scavium-wallet/`. No modifica Git ni el codigo de Wallet o Faucet.

## Requisitos

- Windows: Python 3 (launcher `py -3` o `python.exe`), PowerShell y BSD tar (`tar.exe --version` debe mostrar bsdtar).
- Ubuntu: `sudo apt install python3 libarchive-tools`. GNU tar no genera ZIP.
- Linux: `chmod +x zip_etapa_limpio.sh` si el extractor no conserva el permiso.

## Uso

```powershell
.\zip_etapa_limpio.bat 10.impl6
.\zip_etapa_limpio.bat 10.impl6 --with-faucet
.\zip_etapa_limpio.bat 10.impl6 --with-faucet --dry-run
```

```bash
./zip_etapa_limpio.sh 10.impl6
./zip_etapa_limpio.sh 10.impl6 --with-faucet
./zip_etapa_limpio.sh 10.impl6 --with-faucet --dry-run
```

Salida: `../scavium-wallet-seguimiento/scavium-wallet-10.impl6.zip`, relativa al directorio del script, no al directorio actual. El directorio de salida se crea si no existe durante la generacion efectiva; dry-run no lo crea. Faucet significa el repositorio hermano completo `scavium-netgen` con exclusiones. No se busca GERYON. Ambas modalidades usan el mismo nombre de salida.

El motor Python compartido enumera archivos regulares (incluidos cambios locales y archivos no rastreados), sin copiar contenido. BSD tar comprime directamente desde los originales. Se omiten enlaces simbolicos, junctions y otros reparse points, directorios vacios y las reglas de `zip_etapa_limpio.excludes`. Las reglas se comparan sin distinguir mayusculas; las que contienen `/` se aplican a rutas relativas al directorio padre, las restantes al nombre de cada archivo o directorio. Se preservan `.agent`, `.fvmrc`, `.gitignore`, `.gitattributes`, `pubspec.lock` y configuraciones Wallet de VSCode salvo exclusiones explicitas. No se usa `.gitignore` como filtro automatico.

Se verifica la lista exacta de entradas, ausencia de enlaces simbolicos y CRC de todos los archivos; se calcula SHA-256 antes de sustituir el destino mediante `os.replace` en el mismo sistema de archivos. Un error anterior a la sustitucion conserva el ZIP anterior. El temporal se elimina al terminar normalmente o ante excepciones manejadas; una terminacion forzada puede dejar un directorio `.wallet-zip-*` en el directorio scavium-wallet-seguimiento. No hay reanudacion ni snapshot atomico de los origenes: detener ediciones, builds y servicios que escriban archivos durante el respaldo. No ejecutar dos respaldos simultaneos de la misma etapa.

## Seguridad y alcance

ZIP para compartir codigo, no respaldo privado integral. Las exclusiones cubren nombres conocidos de claves, firmas, archivos de entorno, bases de datos y material de stress. No detectan secretos incrustados en codigo, JSON, documentacion u otros nombres arbitrarios. Revisar el listado `--dry-run` y el contenido antes de compartir. No incluir material privado de firma Android ni datos reales de Wallet/Faucet. Las reglas amplias (por ejemplo `*.b64`, `*.pem`, `*.db`, `build`) tambien pueden excluir fixtures legitimos; revisar antes de modificar las reglas. Los archivos `.env.example` se excluyen si coinciden con `.env.*`; `scavium-faucet.env.example` se conserva. No se implementa el respaldo privado en esta entrega.

## Prueba local

Ejecutar primero `--dry-run` en ambas modalidades. Generar con una etapa de prueba y verificar el listado con `tar -tf` y SHA-256 con `Get-FileHash` o `sha256sum`. Confirmar que no hay claves, que se conservan los archivos de continuidad y que el ZIP sin Faucet no contiene `scavium-netgen/`. No publicar cambios hasta validar en Windows.
