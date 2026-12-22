package vn.cirvia.users.service;

import java.time.Instant;
import java.util.List;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.audit.dto.AdminAuditDtos.AuditRecordCommand;
import vn.cirvia.audit.service.AdminAuditService;
import vn.cirvia.auth.service.AuthService;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ForbiddenException;
import vn.cirvia.users.dto.UserDto;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;

@Service
@PreAuthorize("hasRole('ADMIN')")
public class AdminUserService {
    private final UserRepository users;
    private final UserLockService locks;
    private final AuthService auth;
    private final AdminAuditService audit;

    public AdminUserService(UserRepository users, UserLockService locks, AuthService auth) {
        this(users, locks, auth, null);
    }

    @Autowired
    public AdminUserService(UserRepository users, UserLockService locks, AuthService auth, AdminAuditService audit) {
        this.users = users;
        this.locks = locks;
        this.auth = auth;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public List<UserDto> listUsers() {
        return users.findAll().stream().map(UserDto::fromEntity).toList();
    }

    @Transactional
    public UserDto updateStatus(Long actorId, Long targetId, UserStatus status) {
        if (actorId == null) throw new ForbiddenException("Vui lòng đăng nhập bằng tài khoản quản trị.");
        if (targetId == null || targetId < 1 || status == null) {
            throw new BadRequestException("Mã người dùng hoặc trạng thái không hợp lệ.");
        }
        if (actorId.equals(targetId)) {
            throw new ForbiddenException("Không thể thay đổi trạng thái tài khoản của chính bạn.");
        }
        // Login acquires this same user row lock before issuing a session.
        var target = locks.lockUser(targetId, false);
        if (target.getRole() != UserRole.USER) {
            throw new ForbiddenException("Không thể thay đổi trạng thái tài khoản quản trị viên.");
        }
        UserStatus previous = target.getStatus();
        if (previous != status) {
            target.setStatus(status);
            // Also revoke on unlock: legacy suspended accounts may have old live sessions.
            auth.revokeAllUserSessions(targetId);
            if (audit != null) {
                String actionType = status == UserStatus.SUSPENDED ? "ACCOUNT_LOCK" : "ACCOUNT_UNLOCK";
                audit.record(new AuditRecordCommand(
                        actorId,
                        actionType,
                        "USER",
                        targetId,
                        previous.name(),
                        status.name(),
                        status == UserStatus.SUSPENDED
                                ? "Khóa tài khoản người dùng và thu hồi các phiên đang hoạt động."
                                : "Mở khóa tài khoản người dùng.",
                        "USER",
                        targetId,
                        null,
                        Instant.now()
                ));
            }
        }
        return UserDto.fromEntity(target);
    }
}
