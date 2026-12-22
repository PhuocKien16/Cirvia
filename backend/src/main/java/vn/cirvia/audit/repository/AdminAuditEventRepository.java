package vn.cirvia.audit.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import vn.cirvia.audit.entity.AdminAuditEvent;

public interface AdminAuditEventRepository extends JpaRepository<AdminAuditEvent, Long> {
}
