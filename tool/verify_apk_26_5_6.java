// Use the apksig verifier bundled with the Android SDK, not CLI output formatting.
import com.android.apksig.ApkVerifier;
import java.io.File;
import java.security.MessageDigest;
import java.util.HexFormat;

class VerifyApk {
    public static void main(String[] args) throws Exception {
        if (args.length != 2 || !args[1].matches("[0-9a-f]{64}"))
            throw new IllegalArgumentException("Expected APK path and SHA256 signer");
        var result = new ApkVerifier.Builder(new File(args[0])).build().verify();
        if (!result.isVerified() || result.containsErrors())
            throw new SecurityException("APK cryptographic verification failed");
        var certs = result.getSignerCertificates();
        System.out.println("APK verified; signer count: " + certs.size());
        if (certs.size() != 1) throw new SecurityException("Expected exactly one APK signer");
        if (result.isVerifiedUsingV31Scheme())
            throw new SecurityException("APK signing rotation not authorized");
        var lineage = result.getSigningCertificateLineage();
        if (lineage != null && lineage.size() > 1)
            throw new SecurityException("APK signing rotation not authorized");
        var cert = certs.get(0);
        cert.checkValidity();
        var digest = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(cert.getEncoded()));
        System.out.println("APK signer SHA256: " + digest);
        if (!digest.equals(args[1])) throw new SecurityException("APK signer differs from approved certificate");
        System.out.println("APK signature and pinned signer PASS");
    }
}
