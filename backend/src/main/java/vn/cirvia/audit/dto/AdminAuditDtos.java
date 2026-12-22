package vn.cirvia.audit.dto;

import java.time.Instant;
import java.util.List;

public final class AdminAuditDtos {
    private AdminAuditDtos() {
    }

    public record ActorSummary(
            long id,
            String displayName,
            String email,
            String avatarId) {
    }

    public record AuditEventDto(
            String eventKey,
            Long auditId,
            String eventSource,
            long actorId,
            ActorSummary actor,
            String actionType,
            String targetType,
            long targetId,
            String previousState,
            String newState,
            String reason,
            String relatedType,
            Long relatedId,
            String correlationId,
            Instant occurredAt) {
    }

    public record AuditPageDto(
            List<AuditEventDto> content,
            long totalElements,
            long totalPages,
            int number,
            int size) {
    }

    public record AuditRecordCommand(
            long actorId,
            String actionType,
            String targetType,
            long targetId,
            String previousState,
            String newState,
            String reason,
            String relatedType,
            Long relatedId,
            String correlationId,
            Instant occurredAt) {
    }
}
