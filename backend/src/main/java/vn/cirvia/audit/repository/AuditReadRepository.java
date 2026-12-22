package vn.cirvia.audit.repository;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;
import vn.cirvia.audit.dto.AdminAuditDtos.ActorSummary;

@Repository
public class AuditReadRepository {
    private final NamedParameterJdbcTemplate jdbc;

    public AuditReadRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public record QuerySpec(
            String qLower,
            String actionType,
            String targetType,
            Long actorId,
            Instant fromTime,
            Instant toTime) {
    }

    public record Query(String sql, MapSqlParameterSource params) {}

    public record Row(String eventKey, Long auditId, String eventSource, long actorId, ActorSummary actor,
                      String actionType, String targetType, long targetId, String previousState, String newState,
                      String reason, String relatedType, Long relatedId, String correlationId, Instant occurredAt) {}

    // Match business references before filtering. A filter must never resurrect a covered legacy event.
    private static final String BASE = """
            select concat('AE-', id) event_key, id audit_id, 'AUDIT_EVENT' event_source, actor_id,
                   action_type, target_type, target_id, previous_state, new_state, reason,
                   related_type, related_id, correlation_id, occurred_at
            from admin_audit_events
            union all
            select concat('RP-', r.id), null, 'REPORT_REVIEW', r.reviewed_by,
                   case r.state when 'RESOLVED' then 'REPORT_RESOLVE'
                        when 'DISMISSED' then 'REPORT_DISMISS' else 'REPORT_REVIEW' end,
                   'REPORT', r.id, null, concat('', r.state), r.resolution_note, 'REPORT', r.id, null, r.reviewed_at
            from reports r
            where r.reviewed_by is not null and r.reviewed_at is not null
              and r.state in ('REVIEWED','RESOLVED','DISMISSED')
              and not exists (select 1 from admin_audit_events e where e.related_type='REPORT' and e.related_id=r.id)
            """;

    private static final String ENFORCEMENT = """
            union all
            select concat('ED-', d.id), null, 'ENFORCEMENT_DECISION', d.actor_id,
                   case d.action when 'HIDE' then 'CONTENT_HIDE' when 'RESTORE' then 'CONTENT_RESTORE'
                        when 'REQUEST_DELETE' then 'CONTENT_DELETE_REQUEST'
                        when 'CANCEL_DELETE' then 'CONTENT_DELETE_CANCEL' else 'CONTENT_SOFT_DELETE' end,
                   c.target_type, coalesce(c.post_id,c.comment_id), d.visibility_before, d.visibility_after,
                   d.public_reason, 'ENFORCEMENT_DECISION', d.id, d.command_key, d.created_at
            from enforcement_decisions d join enforcement_cases c on c.id=d.case_id
            where not exists (select 1 from admin_audit_events e
                              where e.related_type='ENFORCEMENT_DECISION' and e.related_id=d.id)
            union all
            select concat('AP-', a.id), null, 'APPEAL_EVENT', a.actor_id,
                   case a.status_after when 'ACCEPTED' then 'APPEAL_ACCEPT' else 'APPEAL_REJECT' end,
                   'APPEAL', a.appeal_id, a.status_before, a.status_after, a.public_reason,
                   'APPEAL_EVENT', a.id, a.command_key, a.created_at
            from content_appeal_events a
            where a.status_before is not null and a.status_after in ('ACCEPTED','REJECTED')
              and not exists (select 1 from admin_audit_events e where e.related_type='APPEAL_EVENT' and e.related_id=a.id)
            """;

    private static final String RETRIES = """
            union all
            select concat('MR-', m.id), null, 'MODERATION_REQUEST', m.requested_by_id,
                   'MODERATION_REANALYZE', 'MODERATION_JOB', m.job_id, null, 'QUEUED', m.reason_code,
                   'MODERATION_REQUEST', m.id, m.client_request_id, m.requested_at
            from moderation_admin_requests m
            where not exists (select 1 from admin_audit_events e
                              where e.related_type='MODERATION_REQUEST' and e.related_id=m.id)
            """;

    public Query query(QuerySpec spec, String key, boolean enforcement, boolean retries) {
        String sources = BASE + (enforcement ? ENFORCEMENT : "") + (retries ? RETRIES : "");
        String sql = " from (" + sources + ") ev left join users u on u.id=ev.actor_id where 1=1";
        var params = new MapSqlParameterSource();
        if (key != null) {
            sql += " and ev.event_key=:key";
            params.addValue("key", key);
        }
        if (spec.actorId() != null) {
            sql += " and ev.actor_id=:actor";
            params.addValue("actor", spec.actorId());
        }
        if (spec.actionType() != null) {
            sql += " and ev.action_type=:action";
            params.addValue("action", spec.actionType());
        }
        if (spec.targetType() != null) {
            sql += " and ev.target_type=:target";
            params.addValue("target", spec.targetType());
        }
        if (spec.fromTime() != null) {
            sql += " and ev.occurred_at>=:startTime";
            params.addValue("startTime", Timestamp.from(spec.fromTime()));
        }
        if (spec.toTime() != null) {
            sql += " and ev.occurred_at<:endTime";
            params.addValue("endTime", Timestamp.from(spec.toTime()));
        }
        if (spec.qLower() != null) {
            // Legacy reasons have not been redacted at rest. Never search raw historical text.
            sql += """
                     and (locate(:q,lower(ev.event_key))>0 or locate(:q,lower(ev.action_type))>0
                      or locate(:q,lower(ev.target_type))>0 or locate(:q,lower(ev.correlation_id))>0
                      or locate(:q,concat('',ev.target_id))>0 or locate(:q,concat('',ev.actor_id))>0
                      or locate(:q,lower(u.display_name))>0 or locate(:q,lower(u.email))>0
                      or (ev.audit_id is not null and locate(:q,lower(ev.reason))>0))
                    """;
            params.addValue("q", spec.qLower());
        }
        return new Query(sql, params);
    }

    public long count(Query query) {
        return jdbc.queryForObject("select count(*)" + query.sql(), query.params(), Long.class);
    }

    public List<Row> fetch(Query query, int limit, long offset) {
        String sql = "select ev.*, u.display_name, u.email, u.avatar_id" + query.sql()
                + " order by ev.occurred_at desc, ev.event_key desc limit :limit offset :offset";
        var params = query.params().addValue("limit", limit).addValue("offset", offset);
        return jdbc.query(sql, params, (rs, i) -> {
            long actorId = rs.getLong("actor_id");
            String name = rs.getString("display_name");
            ActorSummary actor = name == null ? null :
                    new ActorSummary(actorId, name, rs.getString("email"), rs.getString("avatar_id"));
            return new Row(rs.getString("event_key"), rs.getObject("audit_id", Long.class),
                    rs.getString("event_source"), actorId, actor, rs.getString("action_type"),
                    rs.getString("target_type"), rs.getLong("target_id"), rs.getString("previous_state"),
                    rs.getString("new_state"), rs.getString("reason"), rs.getString("related_type"),
                    rs.getObject("related_id", Long.class), rs.getString("correlation_id"),
                    rs.getTimestamp("occurred_at").toInstant());
        });
    }
}
