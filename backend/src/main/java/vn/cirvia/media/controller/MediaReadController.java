package vn.cirvia.media.controller;
import java.nio.file.Files;
import org.springframework.core.io.*;
import org.springframework.http.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.media.service.MediaReadService;
@RestController public class MediaReadController {
    private final MediaReadService media;
    public MediaReadController(MediaReadService media){this.media=media;}
    @RequestMapping(path="/uploads/{filename:.+}",method={RequestMethod.GET,RequestMethod.HEAD}) public ResponseEntity<Resource> read(@PathVariable String filename,@AuthenticationPrincipal UserPrincipal principal)throws java.io.IOException {
        boolean admin=principal!=null&&principal.isEnabled()&&principal.getAuthorities().stream().anyMatch(a->a.getAuthority().equals("ROLE_ADMIN"));
        var path=media.authorized(filename,principal==null?null:principal.getId(),admin);var type=filename.endsWith(".png")?MediaType.IMAGE_PNG:filename.endsWith(".webp")?MediaType.parseMediaType("image/webp"):MediaType.IMAGE_JPEG;
        return ResponseEntity.ok().header("Cache-Control","private, no-store, max-age=0, must-revalidate").contentType(type).contentLength(Files.size(path)).body(new FileSystemResource(path));
    }
}
