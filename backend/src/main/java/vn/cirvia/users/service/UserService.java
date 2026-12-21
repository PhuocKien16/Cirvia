package vn.cirvia.users.service;

import org.springframework.stereotype.Service;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.annotation.Propagation;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ForbiddenException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.media.service.MediaStorageService;
import vn.cirvia.posts.service.PostService;
import vn.cirvia.users.dto.PublicUserProfileDto;
import vn.cirvia.users.dto.UpdateProfileRequest;
import vn.cirvia.users.dto.UserDto;
import vn.cirvia.users.dto.UserSearchDto;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.friends.service.FriendVisibilityService;
import java.util.Locale;

@Service
public class UserService {
    private final UserRepository userRepository;
    private final PostService postService;
    private final MediaStorageService mediaStorage;
    private final UserLockService locks;
    private final BlockPolicyService blocks;
    private final FriendVisibilityService friendVisibility;

    public UserService(UserRepository userRepository, PostService postService, MediaStorageService mediaStorage,
                       UserLockService locks, BlockPolicyService blocks, FriendVisibilityService friendVisibility) {
        this.userRepository = userRepository;
        this.postService = postService;
        this.mediaStorage = mediaStorage;
        this.locks = locks;
        this.blocks = blocks;
        this.friendVisibility = friendVisibility;
    }

    @Transactional(readOnly = true)
    public UserDto getUserProfile(Long id) {
        return UserDto.fromEntity(findById(id));
    }

    @Transactional(readOnly = true)
    public User findById(Long id) {
        return userRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng với mã: " + id));
    }

    /** Internal batch lookup; callers must apply their feature's visibility policy before returning DTOs. */
    @Transactional(readOnly = true)
    public java.util.List<User> findUsers(java.util.Collection<Long> ids) {
        return ids.isEmpty() ? java.util.List.of() : userRepository.findAllById(ids);
    }

    @Transactional(readOnly = true)
    public User findByEmail(String email) {
        return userRepository.findByEmail(email)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng"));
    }

    @Transactional
    public UserDto updateProfile(Long userId, UpdateProfileRequest request) {
        User user = findById(userId);
        if (user.getStatus() != UserStatus.ACTIVE) {
            throw new ForbiddenException("Tài khoản đang bị khóa hoặc hạn chế.");
        }
        // Validate the new reference before changing any persisted profile field.
        String avatar = request.getAvatarId();
        if (avatar != null && !avatar.isBlank() && !avatar.equals(user.getAvatarId())) {
            mediaStorage.validateAvatarReference(avatar, userId);
        }
        user.setDisplayName(request.getDisplayName().strip());
        if (request.isBioProvided()) {
            String bio = request.getBio();
            user.setBio(bio == null || bio.isBlank() ? null : bio.strip());
        }
        if (request.isAvatarIdProvided()) {
            user.setAvatarId(avatar == null || avatar.isBlank() ? null : avatar);
        }
        return UserDto.fromEntity(userRepository.save(user));
    }

    @Transactional(readOnly = true)
    public PublicUserProfileDto getPublicProfile(Long targetUserId, Long viewer) {
        blocks.requireProfileAccess(viewer, targetUserId);
        var profile = PublicUserProfileDto.fromEntity(findPublicUser(targetUserId), postService.getUserPostCount(targetUserId));
        profile.setFriendsCount(friendVisibility.visibleCount(viewer, targetUserId));
        return profile;
    }

    @Transactional(readOnly = true)
    public User findPublicUser(Long id) {
        return userRepository.findByIdAndStatus(id, UserStatus.ACTIVE)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng."));
    }

    /** Called in a relationship transaction, in increasing ID order. */
    @Transactional(propagation = Propagation.MANDATORY)
    public User lockActiveUser(Long id) {
        return locks.lockUser(id, true);
    }

    @Transactional(readOnly = true)
    public Page<UserSearchDto> searchUsers(Long viewerId, String query, int page, int size) {
        if (page < 0 || page > 10000 || size < 1 || size > 50) {
            throw new BadRequestException("Trang phải từ 0 đến 10000; số người mỗi trang từ 1 đến 50.");
        }
        String keyword = query == null ? "" : query.strip();
        var pageable = PageRequest.of(page, size);
        if (keyword.isEmpty()) return Page.empty(pageable);
        if (keyword.length() < 2 || keyword.length() > 50) {
            throw new BadRequestException("Từ khóa tìm kiếm phải từ 2 đến 50 ký tự.");
        }
        // Treat SQL LIKE metacharacters as literal text, including the escape character itself.
        String pattern = "%" + keyword.toLowerCase(Locale.ROOT)
                .replace("!", "!!").replace("%", "!%").replace("_", "!_") + "%";
        return userRepository.searchPublicUsers(pattern, viewerId, UserStatus.ACTIVE, pageable);
    }
}
