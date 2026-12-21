package vn.cirvia.blocking.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.blocking.repository.UserBlockRepository;
import vn.cirvia.common.exception.*;

@Service
@Transactional(readOnly = true)
public class BlockPolicyService {
    public java.util.Set<Long> blockedUsers(Long viewer, java.util.Collection<Long> ids) {
        return ids.isEmpty() ? java.util.Set.of() : new java.util.HashSet<>(repository.blockedUsers(viewer, ids));
    }
    private final UserBlockRepository repository;
    public BlockPolicyService(UserBlockRepository repository) { this.repository = repository; }
    public boolean blockedByMe(Long viewer, Long target) {
        return repository.existsByBlockerIdAndBlockedId(viewer, target);
    }
    public boolean restricted(Long a, Long b) {
        return !a.equals(b) && repository.countBetween(a, b) > 0;
    }
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.MANDATORY)
    public void requireInteraction(Long a, Long b) {
        if (!a.equals(b) && !repository.currentBetween(a, b).isEmpty()) {
            throw new ForbiddenException("Không thể thực hiện tương tác với tài khoản này.");
        }
    }
    public void requireProfileAccess(Long viewer, Long target) {
        if (restricted(viewer, target)) throw new ResourceNotFoundException("Không tìm thấy người dùng.");
    }
}
