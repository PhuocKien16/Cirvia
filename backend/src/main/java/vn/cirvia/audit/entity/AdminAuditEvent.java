package vn.cirvia.audit.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "admin_audit_events")
public class AdminAuditEvent {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "actor_id", nullable = false, updatable = false)
    private Long actorId;

    @Column(name = "action_type", nullable = false, updatable = false, length = 40)
    private String actionType;

    @Column(name = "target_type", nullable = false, updatable = false, length = 30)
    private String targetType;

    @Column(name = "target_id", nullable = false, updatable = false)
    private Long targetId;

    @Column(name = "previous_state", updatable = false, length = 40)
    private String previousState;

    @Column(name = "new_state", updatable = false, length = 40)
    private String newState;

    @Column(name = "reason", updatable = false, length = 1000)
    private String reason;

    @Column(name = "related_type", updatable = false, length = 40)
    private String relatedType;

    @Column(name = "related_id", updatable = false)
    private Long relatedId;

    @Column(name = "correlation_id", updatable = false, length = 64)
    private String correlationId;

    @Column(name = "occurred_at", nullable = false, updatable = false)
    private Instant occurredAt;

    public AdminAuditEvent() {
    }

    public AdminAuditEvent(
            Long actorId,
            String actionType,
            String targetType,
            Long targetId,
            String previousState,
            String newState,
            String reason,
            String relatedType,
            Long relatedId,
            String correlationId,
            Instant occurredAt) {
        this.actorId = actorId;
        this.actionType = actionType;
        this.targetType = targetType;
        this.targetId = targetId;
        this.previousState = previousState;
        this.newState = newState;
        this.reason = reason;
        this.relatedType = relatedType;
        this.relatedId = relatedId;
        this.correlationId = correlationId;
        this.occurredAt = occurredAt != null ? occurredAt : Instant.now();
    }

    @PrePersist
    protected void onCreate() {
        if (occurredAt == null) {
            occurredAt = Instant.now();
        }
    }

    public Long getId() {
        return id;
    }

    public Long getActorId() {
        return actorId;
    }

    public String getActionType() {
        return actionType;
    }

    public String getTargetType() {
        return targetType;
    }

    public Long getTargetId() {
        return targetId;
    }

    public String getPreviousState() {
        return previousState;
    }

    public String getNewState() {
        return newState;
    }

    public String getReason() {
        return reason;
    }

    public String getRelatedType() {
        return relatedType;
    }

    public Long getRelatedId() {
        return relatedId;
    }

    public String getCorrelationId() {
        return correlationId;
    }

    public Instant getOccurredAt() {
        return occurredAt;
    }
}
