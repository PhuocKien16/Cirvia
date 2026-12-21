package vn.cirvia.media.service;
import java.nio.file.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.media.repository.MediaUploadRepository;
import vn.cirvia.posts.service.PostMediaVisibilityService;
import vn.cirvia.users.service.AvatarVisibilityService;
@Service public class MediaReadService {
    private final Path directory;private final MediaUploadRepository uploads;private final PostMediaVisibilityService posts;private final AvatarVisibilityService avatars;
    public MediaReadService(@Value("${app.media.upload-dir:uploads}") String directory,MediaUploadRepository uploads,PostMediaVisibilityService posts,AvatarVisibilityService avatars){this.directory=Path.of(directory).toAbsolutePath().normalize();this.uploads=uploads;this.posts=posts;this.avatars=avatars;}
    @Transactional(readOnly=true) public Path authorized(String filename,Long viewer,boolean admin){
        if(filename==null||!filename.matches("[0-9]+-[a-fA-F0-9-]{36}\\.(jpg|jpeg|png|webp)"))throw unavailable();
        String url="/uploads/"+filename;var refs=posts.references(url);var hidden=refs.stream().filter(r->!r.published()).toList();
        if(!hidden.isEmpty()){if(!admin&&(viewer==null||hidden.stream().anyMatch(r->r.ownerId()!=viewer)))throw unavailable();}
        else if(refs.isEmpty()&&!avatars.publicReference(url)) {var upload=uploads.findByUrl(url).orElseThrow(MediaReadService::unavailable);if(!admin&&(viewer==null||!upload.getOwnerId().equals(viewer)))throw unavailable();}
        try{Path root=directory.toRealPath(),path=directory.resolve(filename).toRealPath();if(!path.startsWith(root)||!Files.isRegularFile(path))throw unavailable();return path;}catch(java.io.IOException failure){throw unavailable();}
    }
    private static ResourceNotFoundException unavailable(){return new ResourceNotFoundException("Ảnh không tồn tại hoặc không được phép truy cập.");}
}
