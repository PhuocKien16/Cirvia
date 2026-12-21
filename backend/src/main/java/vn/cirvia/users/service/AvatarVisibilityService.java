package vn.cirvia.users.service;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.users.repository.UserRepository;
import vn.cirvia.users.entity.UserStatus;
@Service public class AvatarVisibilityService {
    private final UserRepository users;
    public AvatarVisibilityService(UserRepository users){this.users=users;}
    @Transactional(readOnly=true) public boolean publicReference(String url){return users.existsByAvatarIdAndStatus(url,UserStatus.ACTIVE);}
}
