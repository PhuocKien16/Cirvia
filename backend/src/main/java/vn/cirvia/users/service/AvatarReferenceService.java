package vn.cirvia.users.service;

import org.springframework.stereotype.Service;
import vn.cirvia.users.repository.UserRepository;

@Service
public class AvatarReferenceService {
    private final UserRepository users;
    public AvatarReferenceService(UserRepository users) { this.users = users; }
    public boolean isReferenced(String url) { return users.existsByAvatarId(url); }
}
