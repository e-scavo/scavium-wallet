# SCAVIUM TESTNET — guía de pruebas comunitarias (borrador)
Entregar sólo después de autorización del operador, con canal de soporte, versión, enlaces oficiales y SHA256 del paquete específico añadidos por el operador. No es una invitación a usar Mainnet.

## Antes de empezar
- SCAVIUM TESTNET: chain ID 1987374788 (0x7674eec4); Wallet Web y Faucet por HTTPS oficiales confirmados por operador, sin excepciones TLS. No utilizar fondos reales, seed de Mainnet ni una wallet que custodie activos reales.
- Usar únicamente una instalación de prueba y una cuenta dedicada; elegir paquete autorizado para tu plataforma. Comprueba SHA256 y firma/publisher según instrucciones oficiales. No desactives protecciones del sistema ni instales certificados de origen desconocido. Windows requiere confianza autorizada; si no está disponible, utiliza sólo otro canal habilitado. Android APK firmado, Linux DEB/portable en destinos compatibles, Web en origen HTTPS autorizado; iOS no incluido.
- Guarda respaldo cifrado de tu wallet de prueba en lugar privado antes de actualizar. Nunca compartas seed, clave privada, PIN, contraseña ni archivo de respaldo, aunque te lo pidan por soporte.

## Qué probar
1. Abrir la Wallet, crear/importar sólo una cuenta de prueba, confirmar red TESTNET, bloquear/desbloquear y comprobar recuperación tras cerrar y abrir.
2. Consultar balances, copiar importe exacto, revisar Assets y catálogo Faucet. El registro de recuperación de operaciones y seguimiento de contratos son locales de cada instalación; no se sincronizan automáticamente.
3. Revisar una transferencia SCV o ERC-20 con destino de prueba, cantidad y gas; MAX SCV reserva comisión y MAX ERC-20 requiere SCV separado. Puedes cancelar antes de confirmar. Realizar una operación real TESTNET sólo si forma parte del alcance de tu sesión y hay saldo de prueba suficiente.
4. Si el operador habilita reclamos, usar únicamente campañas autorizadas de TESTNET; respetar límites. No repetir si respuesta incierta: recuperar por journal/receipt/estado antes de reintentar. No enviar a Mainnet. No usar cuentas/credenciales administrativas.
5. Owner self-service sólo si el operador te asigna un fixture de prueba y alcance; publicación no equivale a distribución autorizada, y un saldo funded no concede permiso. No modificar recursos ajenos.

## Cómo reportar
Plataforma/SO, versión Wallet, hash del artefacto (si aplica), hora UTC, pasos, resultado esperado/obtenido, código de error y request/transaction ID público si corresponde, captura sanitizada opcional. En navegador no desactivar el bloqueo al perder foco para capturar pantalla; reporte textual es válido. No adjuntar secrets, journal completo, backup, tokens privados, códigos de invitación ni material de autenticación. 
Si observas posible pérdida/duplicación, transferencia no autorizada, exposición privada o acceso indebido, detén la prueba y notifica inmediatamente por el canal oficial; no reproduzcas mediante nuevos pagos. Esta es una red de prueba y sus resultados no certifican Mainnet ni compatibilidad universal. 
