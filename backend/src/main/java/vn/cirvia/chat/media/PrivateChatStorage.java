package vn.cirvia.chat.media;

import java.io.*;
import java.nio.file.*;
import java.security.*;
import java.util.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.FileSystemResource;
import org.springframework.stereotype.Component;
import vn.cirvia.chat.service.*;

/** No resource handler exposes this root. Keys are generated internally, never taken from request paths. */
@Component
public class PrivateChatStorage {
    private final Path root, publicRoot;
    public PrivateChatStorage(@Value("${app.chat.private-media-root:private-chat-media}") String root,
                              @Value("${app.media.upload-dir:uploads}") String publicRoot) {
        this.root=Path.of(root).toAbsolutePath().normalize(); this.publicRoot=Path.of(publicRoot).toAbsolutePath().normalize();
    }
    private void checkRoot() throws IOException {
        // Resolve existing ancestors so symlinks/junctions cannot put a private root under public uploads.
        Path realPrivate=canonical(root),realPublic=canonical(publicRoot);
        if (realPrivate.startsWith(realPublic) || realPublic.startsWith(realPrivate)) throw ChatFailure.unavailable();
        for (Path forbidden:List.of(Path.of("static"),Path.of("public"),Path.of("src/main/resources"),Path.of("backend/src/main/resources"))) {
            if (realPrivate.startsWith(canonical(forbidden.toAbsolutePath().normalize()))) throw ChatFailure.unavailable();
        }
        Files.createDirectories(root);
        if (!root.toRealPath().equals(realPrivate)) throw ChatFailure.unavailable();
    }
    private static Path canonical(Path path) throws IOException {
        if (Files.exists(path)) return path.toRealPath();
        Path parent=path.getParent();
        if (parent==null) throw ChatFailure.unavailable();
        return canonical(parent).resolve(path.getFileName()).normalize();
    }
    public Path path(String key, boolean partial) {
        if (key==null || !key.matches("[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\\.bin")) throw ChatFailure.unavailable();
        try {
            checkRoot(); Path file=root.resolve(key+(partial?".part":"")).normalize();
            if (!file.getParent().equals(root) || Files.isSymbolicLink(file)) throw ChatFailure.unavailable();
            return file;
        } catch (IOException failure) { throw ChatFailure.unavailable(); }
    }
    public Path receive(String key, InputStream input, long expectedBytes, String expectedSha) {
        Path temporary=path(key,true);
        try {
            MessageDigest digest=MessageDigest.getInstance("SHA-256");
            try (var out=Files.newOutputStream(temporary,StandardOpenOption.CREATE_NEW,StandardOpenOption.WRITE)) {
                byte[] buffer=new byte[64*1024]; long total=0; int count;
                while ((count=input.read(buffer))!=-1) {
                    total+=count;
                    if (total>expectedBytes) throw new ChatFailure(413,"MEDIA_TOO_LARGE","Bytes tải lên vượt kích thước đã khai báo.");
                    out.write(buffer,0,count); digest.update(buffer,0,count);
                }
                if (total!=expectedBytes || !HexFormat.of().formatHex(digest.digest()).equals(expectedSha)) {
                    throw new ChatFailure(400,"MEDIA_CHECKSUM_MISMATCH","Kích thước hoặc SHA-256 của media không khớp.");
                }
            }
            return temporary;
        } catch (IOException failure) { throw ChatFailure.unavailable(); }
        catch (NoSuchAlgorithmException failure) { throw new IllegalStateException("SHA-256 unavailable"); }
    }
    public void promote(String key) {
        try { Files.move(path(key,true),path(key,false),StandardCopyOption.ATOMIC_MOVE); }
        catch (IOException failure) { throw ChatFailure.unavailable(); }
    }
    public FileSystemResource resource(String key, long expectedBytes) {
        Path file=path(key,false);
        try {
            if (!Files.isRegularFile(file,LinkOption.NOFOLLOW_LINKS) || Files.size(file)!=expectedBytes) throw ChatAuthorization.missing();
            return new FileSystemResource(file);
        } catch (IOException failure) { throw ChatFailure.unavailable(); }
    }
    public boolean discardGeneration(String key) {
        // Best effort only; expired rows retain their key so scheduled cleanup can retry.
        if (key==null) return true;
        try { Files.deleteIfExists(path(key,true)); Files.deleteIfExists(path(key,false)); return true; }
        catch (IOException | RuntimeException ignored) { return false; /* no secrets/paths in logs */ }
    }
}
