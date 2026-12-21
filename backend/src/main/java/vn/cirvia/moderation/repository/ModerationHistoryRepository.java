package vn.cirvia.moderation.repository;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.sql.*;
import java.time.*;
import java.util.*;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.namedparam.*;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Repository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import vn.cirvia.moderation.*;
import vn.cirvia.moderation.config.ModerationProperties;
import static vn.cirvia.moderation.ModerationAnalysis.*;

/** Owns only moderation tables. JDBC permits a truthful readiness response before the approved schema exists. */
@Repository
public class ModerationHistoryRepository {
    public record Job(long id, TargetType type, long targetId, String fingerprint, String model,
                      String ruleVersion, String redactionVersion, String status, int attempt) {}
    public record Stored(long id, Job job, ModerationProvider.Result provider, Decision decision,
                         Instant evaluatedAt, Instant validUntil, int analysisAttempt) {
        public Stored(long id,Job job,ModerationProvider.Result provider,Decision decision,Instant evaluatedAt,Instant validUntil) {
            this(id,job,provider,decision,evaluatedAt,validUntil,job.attempt());
        }
    }
    public record Filter(int page, int size, String q, String targetType, String analysisStatus,
                         String priorityLevel, String recommendedAction, Boolean flagged,
                         String category, String view, String order, Instant from, Instant to, String model) {
        public Filter(int page,int size,String q,String targetType,String analysisStatus,String priorityLevel,
                String recommendedAction,Boolean flagged,String category,String view,String order,Instant from,Instant to) {
            this(page,size,q,targetType,analysisStatus,priorityLevel,recommendedAction,flagged,category,view,order,from,to,null);
        }
    }
    public record Stats(long totalRecords, long completed, long needsReview, long highPriority, long failed, long unavailable) {}
    public record QueueRow(long id,String targetType,long targetId,String jobStatus,int attemptCount,String configuredModel,
            Instant createdAt,Instant updatedAt,Instant nextAttemptAt,Instant lockedUntil,Long latestAnalysisId,
            Integer latestAnalysisAttempt,String errorCode) {}
    public record QueueCounts(long queued,long processing,long failed,long completed,long superseded) {}
    public record QueueFilter(int page,int size,String targetType,String jobStatus,String model) {}
    public record QueuePage(List<QueueRow> content,long totalElements,long totalPages,int number,int size,QueueCounts counts,Instant asOf) {}
    private final NamedParameterJdbcTemplate jdbc;
    private final TransactionTemplate transactions;
    private final ObjectMapper json;
    private final ModerationRequestRepository requests;
    private volatile long checkedAt;
    private volatile String readiness = "SCHEMA_MISSING";
    private static final String FROM = " from moderation_analyses a join moderation_jobs j on j.id=a.job_id ";
    private static final String COLUMNS = "a.*, j.target_type, j.post_id, j.comment_id, j.source_fingerprint, "
            + "j.configured_model, j.rule_version as job_rule, j.redaction_version, j.job_status, j.attempt_count";

    public ModerationHistoryRepository(NamedParameterJdbcTemplate jdbc, PlatformTransactionManager manager, ObjectMapper json) {
        this(jdbc,manager,json,null);
    }
    @Autowired public ModerationHistoryRepository(NamedParameterJdbcTemplate jdbc, PlatformTransactionManager manager, ObjectMapper json,ModerationRequestRepository requests) {
        this.jdbc = jdbc; this.transactions = new TransactionTemplate(manager); this.json = json;this.requests=requests;
    }
    public String readiness() {
        long now = System.currentTimeMillis();
        if (now - checkedAt < 2000) return readiness;
        synchronized (this) {
            if (now - checkedAt < 2000) return readiness;
            try {
                jdbc.getJdbcTemplate().queryForList("select id from moderation_jobs where 1=0");
                jdbc.getJdbcTemplate().queryForList("select id from moderation_analyses where 1=0");
                readiness = "READY";
            } catch (DataAccessException failure) {
                Throwable cause = failure.getRootCause();
                readiness = cause instanceof SQLException sql && sql.getSQLState() != null && sql.getSQLState().startsWith("42")
                        ? "SCHEMA_MISSING" : "DATABASE_UNAVAILABLE";
            }
            checkedAt = now; return readiness;
        }
    }
    /** Called in the content transaction; no OpenAI I/O occurs here. */
    public long register(TargetType type, long targetId, String text, ModerationProperties properties, String policy) {
        String field = type == TargetType.POST ? "post_id" : "comment_id";
        var p = new MapSqlParameterSource().addValue("target", targetId).addValue("type", type.name())
                .addValue("fingerprint", ModerationEngine.fingerprint(text)).addValue("model", properties.model())
                .addValue("rule", policy).addValue("redaction", TextRedactor.VERSION).addValue("now", Timestamp.from(Instant.now()));
        var found = jdbc.query("select * from moderation_jobs where " + field + "=:target and source_fingerprint=:fingerprint"
                + " and configured_model=:model and rule_version=:rule and redaction_version=:redaction for update", p, this::job);
        long id;
        if (found.isEmpty()) {
            var key = new GeneratedKeyHolder();
            p.addValue("post", type == TargetType.POST ? targetId : null).addValue("comment", type == TargetType.COMMENT ? targetId : null);
            jdbc.update("insert into moderation_jobs(target_type,post_id,comment_id,source_fingerprint,configured_model,rule_version,"
                    + "redaction_version,job_status,attempt_count,created_at,updated_at) values(:type,:post,:comment,:fingerprint,:model,:rule,:redaction,'QUEUED',0,:now,:now)",
                    p, key, new String[]{"id"});
            id = Objects.requireNonNull(key.getKey()).longValue();
        } else {
            var existing = found.get(0); id = existing.id();
            var latest = latest(id);
            boolean fresh = latest.isPresent() && latest.get().validUntil() != null && latest.get().validUntil().isAfter(Instant.now());
            String status = fresh ? (latest.get().provider().analysisStatus() == ModerationProvider.Status.COMPLETED ? "COMPLETED" : "FAILED") : "QUEUED";
            if (!Set.of("QUEUED", "PROCESSING").contains(existing.status()) || "SUPERSEDED".equals(existing.status())) {
                jdbc.update("update moderation_jobs set job_status=:state,next_attempt_at=null,locked_until=null,updated_at=:now where id=:id",
                        new MapSqlParameterSource().addValues(p.getValues()).addValue("state", status).addValue("id", id));
            }
        }
        p.addValue("id", id);
        jdbc.update("update moderation_jobs set job_status='SUPERSEDED',updated_at=:now where " + field
                + "=:target and id<>:id and job_status<>'SUPERSEDED'", p);
        return id;
    }
    public List<Long> due(int limit) {
        return jdbc.queryForList("select id from moderation_jobs where (job_status='QUEUED' and (next_attempt_at is null or next_attempt_at<=:now)) or "
                + "(job_status='FAILED' and next_attempt_at<=:now) or (job_status='PROCESSING' and locked_until<:now) order by id limit :limit",
                Map.of("now", Timestamp.from(Instant.now()), "limit", limit), Long.class);
    }
    public Optional<Job> claim(long id) {
        return transactions.execute(status -> {
            var p = new MapSqlParameterSource("id", id).addValue("now", Timestamp.from(Instant.now()));
            var rows = jdbc.query("select * from moderation_jobs where id=:id and ((job_status='QUEUED' and (next_attempt_at is null or next_attempt_at<=:now)) or "
                    + "(job_status='FAILED' and next_attempt_at<=:now) or (job_status='PROCESSING' and locked_until<:now)) for update", p, this::job);
            if (rows.isEmpty()) return Optional.empty();
            // V13 supports a bounded initial cycle; old failures with no scheduled retry stay untouched.
            // An expired lease does not prove whether the provider charged or returned a result.
            if(rows.get(0).attempt()>=attemptCeiling(id)) {
                jdbc.update("update moderation_jobs set job_status='FAILED',next_attempt_at=null,locked_until=null,updated_at=:now where id=:id",p);
                return Optional.empty();
            }
            p.addValue("lease", Timestamp.from(Instant.now().plusSeconds(120)));
            jdbc.update("update moderation_jobs set job_status='PROCESSING',attempt_count=attempt_count+1,next_attempt_at=null,locked_until=:lease,updated_at=:now where id=:id", p);
            var row = rows.get(0);
            return Optional.of(new Job(row.id(), row.type(), row.targetId(), row.fingerprint(), row.model(), row.ruleVersion(),
                    row.redactionVersion(), "PROCESSING", row.attempt() + 1));
        });
    }
    public void supersede(Job job) {
        jdbc.update("update moderation_jobs set job_status='SUPERSEDED',locked_until=null,updated_at=:now where id=:id and attempt_count=:attempt",
                Map.of("id", job.id(), "attempt", job.attempt(), "now", Timestamp.from(Instant.now())));
    }
    public boolean complete(Job job, ModerationProvider.Result result, Decision decision, ModerationProperties properties) {
        return Boolean.TRUE.equals(transactions.execute(transaction -> {
            var locked = jdbc.query("select * from moderation_jobs where id=:id for update", Map.of("id", job.id()), this::job);
            // Reconcile an acknowledged-lost commit without inserting twice or calling the provider again.
            var saved=jdbc.queryForObject("select count(*) from moderation_analyses where job_id=:job and attempt_number=:attempt",
                    Map.of("job",job.id(),"attempt",job.attempt()),Long.class);
            if(saved!=null&&saved>0)return true;
            if (locked.isEmpty() || !Set.of("PROCESSING", "SUPERSEDED").contains(locked.get(0).status()) || locked.get(0).attempt() != job.attempt()) return false;
            // Preserve a real completed attempt even if the user edited the source during provider I/O.
            // The old job stays SUPERSEDED and is excluded from the current-content queue.
            boolean superseded = "SUPERSEDED".equals(locked.get(0).status());
            boolean done = result.analysisStatus() == ModerationProvider.Status.COMPLETED;
            Instant now = Instant.now();
            var p = new MapSqlParameterSource().addValue("job", job.id()).addValue("attempt", job.attempt())
                    .addValue("providerAttempts", result.attempts()).addValue("status", result.analysisStatus().name())
                    .addValue("flagged", result.providerFlagged()).addValue("flags", done ? encode(result.categoryFlags()) : null)
                    .addValue("scores", done ? encode(result.categoryScores()) : null).addValue("types", done ? encode(result.categoryAppliedInputTypes()) : null)
                    .addValue("model", result.model()).addValue("request", result.providerRequestId())
                    .addValue("action", decision.recommendedAction() == null ? null : decision.recommendedAction().name())
                    .addValue("priority", decision.priorityLevel() == null ? null : decision.priorityLevel().name())
                    .addValue("rank", decision.priorityLevel() == null ? null : decision.priorityLevel().ordinal() + 1)
                    .addValue("score", decision.riskPriorityScore()).addValue("rule", decision.ruleVersion())
                    .addValue("reasons", encode(decision.reasonCodes())).addValue("error", result.errorCode())
                    .addValue("now", Timestamp.from(now)).addValue("valid", Timestamp.from(now.plus(done ? properties.cacheTtl() : properties.failureCooldown())));
            jdbc.update("insert into moderation_analyses(job_id,attempt_number,provider_attempts,analysis_status,provider_flagged,category_flags,category_scores,"
                    + "category_applied_input_types,provider_model,provider_request_id,recommended_action,priority_level,priority_rank,risk_priority_score,rule_version,reason_codes,error_code,evaluated_at,valid_until) "
                    + "values(:job,:attempt,:providerAttempts,:status,:flagged,:flags,:scores,:types,:model,:request,:action,:priority,:rank,:score,:rule,:reasons,:error,:now,:valid)", p);
            p.addValue("state", superseded ? "SUPERSEDED" : done ? "COMPLETED" : "FAILED");
            boolean retry=!superseded&&!done&&job.attempt()<attemptCeiling(job.id())&&Set.of("TIMEOUT","NETWORK_ERROR","UPSTREAM_UNAVAILABLE").contains(result.errorCode());
            p.addValue("next",retry?Timestamp.from(now.plus(properties.failureCooldown())):null);
            jdbc.update("update moderation_jobs set job_status=:state,next_attempt_at=:next,locked_until=null,updated_at=:now where id=:job", p);
            return true;
        }));
    }
    public Optional<Stored> latest(long job) {
        return jdbc.query("select " + COLUMNS + FROM + " where j.id=:job order by a.attempt_number desc limit 1", Map.of("job", job), this::stored).stream().findFirst();
    }
    private int attemptCeiling(long job){return requests==null?2:requests.attemptCeiling(job);}
    public Optional<Job> lock(long id){return jdbc.query("select * from moderation_jobs where id=:id for update",Map.of("id",id),this::job).stream().findFirst();}
    /** Caller holds the job lock and commits this together with the V18 audit. */
    public void requeue(long id,Instant now){jdbc.update("update moderation_jobs set job_status='QUEUED',locked_until=null,next_attempt_at=null,updated_at=:now where id=:id",Map.of("id",id,"now",Timestamp.from(now)));}
    public Optional<Stored> detail(long id) {
        return jdbc.query("select " + COLUMNS + FROM + " where a.id=:id", Map.of("id", id), this::stored).stream().findFirst();
    }
    public QueuePage queue(QueueFilter filter) {
        var where=new StringBuilder(" where 1=1");var p=new MapSqlParameterSource();
        if(filter.targetType()!=null){where.append(" and j.target_type=:type");p.addValue("type",filter.targetType());}
        if(filter.jobStatus()!=null){where.append(" and j.job_status=:state");p.addValue("state",filter.jobStatus());}
        if(filter.model()!=null){where.append(" and j.configured_model=:model");p.addValue("model",filter.model());}
        Long total=jdbc.queryForObject("select count(*) from moderation_jobs j"+where,p,Long.class);
        p.addValue("size",filter.size()).addValue("offset",(long)filter.page()*filter.size());
        var rows=jdbc.query("select j.*,a.id as analysis_id,a.attempt_number as analysis_attempt,a.error_code from moderation_jobs j "
                +"left join moderation_analyses a on a.job_id=j.id and a.attempt_number=(select max(x.attempt_number) from moderation_analyses x where x.job_id=j.id)"
                +where+" order by j.updated_at desc,j.id desc limit :size offset :offset",p,(r,n)->{
            var type=r.getString("target_type");var state=r.getString("job_status");
            Long analysisId=r.getObject("analysis_id")==null?null:r.getLong("analysis_id");
            Integer analysisAttempt=r.getObject("analysis_attempt")==null?null:r.getInt("analysis_attempt");
            String error="FAILED".equals(state)&&!Objects.equals(analysisAttempt,r.getInt("attempt_count"))?"WORKER_OUTCOME_UNKNOWN":r.getString("error_code");
            return new QueueRow(r.getLong("id"),type,r.getLong("POST".equals(type)?"post_id":"comment_id"),state,r.getInt("attempt_count"),
                    r.getString("configured_model"),r.getTimestamp("created_at").toInstant(),r.getTimestamp("updated_at").toInstant(),
                    instant(r,"next_attempt_at"),instant(r,"locked_until"),analysisId,analysisAttempt,error);
        });
        // Global job counts, explicitly separate from analysis filters/history KPI.
        var states=jdbc.queryForList("select job_status,count(*) as n from moderation_jobs group by job_status",Map.of());
        var counts=new HashMap<String,Long>();for(var state:states)counts.put((String)state.get("job_status"),((Number)state.get("n")).longValue());
        long count=total==null?0:total;
        return new QueuePage(rows,count,(count+filter.size()-1)/filter.size(),filter.page(),filter.size(),
                new QueueCounts(counts.getOrDefault("QUEUED",0L),counts.getOrDefault("PROCESSING",0L),counts.getOrDefault("FAILED",0L),
                        counts.getOrDefault("COMPLETED",0L),counts.getOrDefault("SUPERSEDED",0L)),Instant.now());
    }
    private static Instant instant(ResultSet row,String name)throws SQLException {Timestamp value=row.getTimestamp(name);return value==null?null:value.toInstant();}
    private record Condition(String sql, MapSqlParameterSource parameters) {}
    private Condition condition(Filter f) {
        var sql = new StringBuilder(" where 1=1 "); var p = new MapSqlParameterSource();
        if ("current".equals(f.view())) sql.append(" and j.job_status<>'SUPERSEDED' and a.attempt_number=(select max(x.attempt_number) from moderation_analyses x where x.job_id=j.id)");
        String[][] fields = {{"type", "j.target_type", f.targetType()}, {"state", "a.analysis_status", f.analysisStatus()},
                {"priority", "a.priority_level", f.priorityLevel()}, {"action", "a.recommended_action", f.recommendedAction()}};
        for (String[] field : fields) if (field[2] != null) { sql.append(" and ").append(field[1]).append("=:").append(field[0]); p.addValue(field[0], field[2]); }
        if (f.flagged() != null) { sql.append(" and a.provider_flagged=:flagged"); p.addValue("flagged", f.flagged()); }
        if (f.from() != null) { sql.append(" and a.evaluated_at>=:from"); p.addValue("from", Timestamp.from(f.from())); }
        if (f.to() != null) { sql.append(" and a.evaluated_at<:to"); p.addValue("to", Timestamp.from(f.to())); }
        if (f.model() != null) { sql.append(" and (a.provider_model=:model or j.configured_model=:model)"); p.addValue("model", f.model()); }
        if (f.category() != null) { sql.append(" and replace(a.category_flags,' ','') like :category escape '!'"); p.addValue("category", "%\"" + f.category() + "\":true%"); }
        if (f.q() != null && !f.q().isBlank()) {
            sql.append(" and (lower(a.provider_request_id) like :q escape '!' or lower(a.reason_codes) like :q escape '!'");
            String q = f.q().toLowerCase(Locale.ROOT).replace("!", "!!").replace("%", "!%").replace("_", "!_");
            p.addValue("q", "%" + q + "%");
            try { long id = Long.parseLong(f.q()); sql.append(" or j.post_id=:target or j.comment_id=:target"); p.addValue("target", id); }
            catch (NumberFormatException ignored) { /* Search remains text-only. */ }
            sql.append(')');
        }
        return new Condition(sql.toString(), p);
    }
    public List<Stored> list(Filter f) {
        var c = condition(f); c.parameters().addValue("limit", f.size()).addValue("offset", (long) f.page() * f.size());
        String order = "PRIORITY_DESC".equals(f.order()) ? "a.priority_rank desc,a.risk_priority_score desc,a.evaluated_at asc,a.id asc" : "a.evaluated_at desc,a.id desc";
        return jdbc.query("select " + COLUMNS + FROM + c.sql() + " order by " + order + " limit :limit offset :offset", c.parameters(), this::stored);
    }
    public Stats statistics(Filter f) {
        var c = condition(f);
        return jdbc.queryForObject("select count(*) as total,coalesce(sum(case when a.analysis_status='COMPLETED' then 1 else 0 end),0) as completed,"
                + "coalesce(sum(case when a.analysis_status='COMPLETED' and a.recommended_action='REVIEW' then 1 else 0 end),0) as review,"
                + "coalesce(sum(case when a.analysis_status='COMPLETED' and a.priority_level='HIGH' then 1 else 0 end),0) as high,"
                + "coalesce(sum(case when a.analysis_status='FAILED' then 1 else 0 end),0) as failed,"
                + "coalesce(sum(case when a.analysis_status='UNAVAILABLE' then 1 else 0 end),0) as unavailable" + FROM + c.sql(), c.parameters(),
                (r, n) -> new Stats(r.getLong("total"), r.getLong("completed"), r.getLong("review"), r.getLong("high"), r.getLong("failed"), r.getLong("unavailable")));
    }
    private Job job(ResultSet r, int row) throws SQLException {
        TargetType type = TargetType.valueOf(r.getString("target_type"));
        return new Job(r.getLong("id"), type, r.getLong(type == TargetType.POST ? "post_id" : "comment_id"), r.getString("source_fingerprint"),
                r.getString("configured_model"), r.getString("rule_version"), r.getString("redaction_version"), r.getString("job_status"), r.getInt("attempt_count"));
    }
    private Stored stored(ResultSet r, int row) throws SQLException {
        var type = TargetType.valueOf(r.getString("target_type"));
        var job = new Job(r.getLong("job_id"), type, r.getLong(type == TargetType.POST ? "post_id" : "comment_id"), r.getString("source_fingerprint"),
                r.getString("configured_model"), r.getString("job_rule"), r.getString("redaction_version"), r.getString("job_status"), r.getInt("attempt_count"));
        var status = ModerationProvider.Status.valueOf(r.getString("analysis_status"));
        ModerationProvider.Result provider = status == ModerationProvider.Status.COMPLETED
                ? new ModerationProvider.Result(status, r.getBoolean("provider_flagged"), decode(r.getString("category_flags"), new TypeReference<Map<String, Boolean>>() {}),
                    decode(r.getString("category_scores"), new TypeReference<Map<String, Double>>() {}), decode(r.getString("category_applied_input_types"), new TypeReference<Map<String, List<String>>>() {}),
                    r.getString("provider_model"), r.getString("provider_request_id"), null, r.getInt("provider_attempts"))
                : ModerationProvider.Result.failure(status, r.getString("error_code"), r.getInt("provider_attempts"));
        String action = r.getString("recommended_action"), priority = r.getString("priority_level");
        var score = r.getObject("risk_priority_score");
        var decision = new Decision(action == null ? null : RecommendedAction.valueOf(action), priority == null ? null : PriorityLevel.valueOf(priority),
                score == null ? null : ((Number) score).doubleValue(), r.getString("rule_version"), decode(r.getString("reason_codes"), new TypeReference<List<String>>() {}));
        Timestamp valid = r.getTimestamp("valid_until");
        return new Stored(r.getLong("id"), job, provider, decision, r.getTimestamp("evaluated_at").toInstant(), valid == null ? null : valid.toInstant(),r.getInt("attempt_number"));
    }
    private String encode(Object value) {
        try { return json.writeValueAsString(value); }
        catch (Exception failure) { throw new IllegalStateException("MODERATION_SERIALIZATION_FAILED"); }
    }
    private <T> T decode(String value, TypeReference<T> type) {
        try { return json.readValue(value, type); }
        catch (Exception failure) { throw new IllegalStateException("MODERATION_RECORD_INVALID"); }
    }
}
