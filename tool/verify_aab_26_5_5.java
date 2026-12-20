// Java 17 source launcher. Verify all payload entries and match the pinned leaf.
import java.io.*;
import java.util.*;
import java.util.jar.*;
import java.security.*;
import java.security.cert.X509Certificate;

class VerifyAab {
    public static void main(String[] args) throws Exception {
        if (args.length != 2 || !args[1].matches("[0-9a-f]{64}"))
            throw new IllegalArgumentException("Expected AAB path and SHA256 signer");
        int payloads = 0;
        Set<String> seen = new HashSet<>();
        try (JarFile jar = new JarFile(args[0], true)) {
            if (jar.getManifest() == null) throw new SecurityException("Missing manifest");
            var entries = jar.entries();
            while (entries.hasMoreElements()) {
                var entry = entries.nextElement();
                if (!seen.add(entry.getName())) throw new SecurityException("Duplicate entry");
                if (entry.isDirectory()) continue;
                try (var in = jar.getInputStream(entry)) {
                    in.transferTo(OutputStream.nullOutputStream());
                }
                String upper = entry.getName().toUpperCase(Locale.ROOT);
                if (upper.equals("META-INF/MANIFEST.MF") ||
                    upper.matches("META-INF/[^/]+\\.(SF|RSA|DSA|EC)")) continue;
                var signers = entry.getCodeSigners();
                if (signers == null || signers.length != 1)
                    throw new SecurityException("Unsigned or multisigned payload");
                var leaf = (X509Certificate) signers[0].getSignerCertPath().getCertificates().get(0);
                leaf.checkValidity();
                var digest = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(leaf.getEncoded()));
                if (!digest.equals(args[1])) throw new SecurityException("Wrong AAB signer");
                payloads++;
            }
        }
        if (payloads == 0) throw new SecurityException("Empty payload");
        System.out.println("AAB signature and pinned signer PASS; entries=" + payloads);
    }
}
