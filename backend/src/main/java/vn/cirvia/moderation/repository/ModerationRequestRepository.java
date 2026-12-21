package vn.cirvia.moderation.repository;

import java.sql.*;
import java.time.Instant;
import java.util.*;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.namedparam.*;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Repository;

/** Only owns the approved V18 metadata audit table. */
@Repository
public class ModerationRequestRepository {
    public record Audit(long id,long requestedById,String clientRequestId,long jobId,Long sourceAnalysisId,
            String sourceFingerprint,String actionType,String reasonCode,int attemptBaseline,Instant requestedAt) {}
    private final NamedParameterJdbcTemplate jdbc;private volatile long checked;private volatile boolean ready;
    public ModerationRequestRepository(NamedParameterJdbcTemplate jdbc){this.jdbc=jdbc;}
    public boolean available(){
        long now=System.currentTimeMillis();if(now-checked<2000)return ready;
        synchronized(this){if(now-checked<2000)return ready;
            try{jdbc.getJdbcTemplate().queryForList("select id,attempt_baseline from moderation_admin_requests where 1=0");ready=true;}
            catch(DataAccessException failure){ready=false;}checked=now;return ready;
        }
    }
    public Optional<Audit> replay(long actor,String uuid){return jdbc.query("select * from moderation_admin_requests where requested_by_id=:actor and client_request_id=:uuid",Map.of("actor",actor,"uuid",uuid),this::row).stream().findFirst();}
    public Optional<Audit> latest(long job){return jdbc.query("select * from moderation_admin_requests where job_id=:job order by id desc limit 1",Map.of("job",job),this::row).stream().findFirst();}
    public int attemptCeiling(long job){return available()?latest(job).map(a->Math.addExact(a.attemptBaseline(),2)).orElse(2):2;}
    public long recentByActor(long actor,Instant since){return Objects.requireNonNull(jdbc.queryForObject("select count(*) from moderation_admin_requests where requested_by_id=:actor and requested_at>=:since",Map.of("actor",actor,"since",Timestamp.from(since)),Long.class));}
    public Audit insert(long actor,String uuid,long job,Long analysis,String fingerprint,String reason,int baseline,Instant now){
        var p=new MapSqlParameterSource().addValue("actor",actor).addValue("uuid",uuid).addValue("job",job).addValue("analysis",analysis)
                .addValue("fingerprint",fingerprint).addValue("reason",reason).addValue("baseline",baseline).addValue("now",Timestamp.from(now));
        var key=new GeneratedKeyHolder();jdbc.update("insert into moderation_admin_requests(requested_by_id,client_request_id,job_id,source_analysis_id,source_fingerprint,action_type,reason_code,attempt_baseline,requested_at) values(:actor,:uuid,:job,:analysis,:fingerprint,'REANALYZE',:reason,:baseline,:now)",p,key,new String[]{"id"});
        return new Audit(Objects.requireNonNull(key.getKey()).longValue(),actor,uuid,job,analysis,fingerprint,"REANALYZE",reason,baseline,now);
    }
    public long count(long job){return Objects.requireNonNull(jdbc.queryForObject("select count(*) from moderation_admin_requests where job_id=:job",Map.of("job",job),Long.class));}
    public List<Audit> list(long job,int page,int size){return jdbc.query("select * from moderation_admin_requests where job_id=:job order by id desc limit :size offset :offset",Map.of("job",job,"size",size,"offset",(long)page*size),this::row);}
    private Audit row(ResultSet r,int n)throws SQLException {return new Audit(r.getLong("id"),r.getLong("requested_by_id"),r.getString("client_request_id"),r.getLong("job_id"),r.getObject("source_analysis_id")==null?null:r.getLong("source_analysis_id"),r.getString("source_fingerprint"),r.getString("action_type"),r.getString("reason_code"),r.getInt("attempt_baseline"),r.getTimestamp("requested_at").toInstant());}
}
