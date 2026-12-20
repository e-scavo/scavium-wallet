// Match the existing Gradle release signing configuration without exposing credentials.
import java.io.*;
import java.nio.file.*;
import java.security.*;
import java.security.cert.X509Certificate;
import java.util.*;

class VerifyAndroidKeystore {
    static String required(Properties p, String name) {
        String v = p.getProperty(name);
        if (v == null || v.isBlank()) throw new IllegalArgumentException("Missing signing property: " + name);
        return v;
    }

    public static void main(String[] args) {
        try {
            if (args.length != 2 || !args[1].matches("[0-9a-f]{64}"))
                throw new IllegalArgumentException("Arguments");
            Path properties = Path.of(args[0]).toAbsolutePath().normalize();
            Properties p = new Properties();
            try (var in = Files.newInputStream(properties)) { p.load(in); }
            Path file = properties.getParent().resolve(required(p, "storeFile")).normalize();
            char[] password = required(p, "storePassword").toCharArray();
            char[] keyPassword = required(p, "keyPassword").toCharArray();
            try {
                KeyStore store = KeyStore.getInstance(file.toFile(), password);
                String alias = required(p, "keyAlias");
                if (!(store.getKey(alias, keyPassword) instanceof PrivateKey))
                    throw new SecurityException("No private signing key");
                var cert = (X509Certificate) store.getCertificate(alias);
                cert.checkValidity();
                var actual = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(cert.getEncoded()));
                System.out.println("Android configured signer SHA256: " + actual);
                if (!actual.equals(args[1])) {
                    System.err.println("Android configured signer differs from approved certificate");
                    System.exit(2);
                }
                System.out.println("Android signing identity preflight PASS");
            } finally {
                Arrays.fill(password, '\0');
                Arrays.fill(keyPassword, '\0');
            }
        } catch (Exception e) {
            // Do not expose paths, credentials, alias or provider error messages.
            System.err.println("Android keystore preflight failed: " + e.getClass().getSimpleName());
            System.exit(1);
        }
    }
}
