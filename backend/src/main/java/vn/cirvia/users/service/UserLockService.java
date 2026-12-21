package vn.cirvia.users.service;

import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;

/** Shared ordered locking for friendship, blocking and direct social writes; no dependency on post services. */
@Service
public class UserLockService {
    private final UserRepository repository;
    public UserLockService(UserRepository repository) { this.repository = repository; }

    @Transactional(propagation = Propagation.MANDATORY)
    public User lockUser(Long id, boolean activeRequired) {
        User user = repository.findLockedById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng."));
        if (activeRequired && user.getStatus() != UserStatus.ACTIVE) {
            throw new ResourceNotFoundException("Không tìm thấy người dùng.");
        }
        return user;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public Map<Long, User> lockActiveUsers(Collection<Long> ids) {
        Map<Long, User> users = new LinkedHashMap<>();
        for (Long id : new TreeSet<>(ids)) users.put(id, lockUser(id, true));
        return users;
    }
}
