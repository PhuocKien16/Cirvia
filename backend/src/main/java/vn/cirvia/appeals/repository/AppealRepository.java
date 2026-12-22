package vn.cirvia.appeals.repository;
import java.sql.*;
import java.time.Instant;
import java.util.*;
import org.springframework.jdbc.core.namedparam.*;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Repository;
import vn.cirvia.appeals.AppealModels.*;
@Repository public class AppealRepository {
    private final NamedParameterJdbcTemplate jdbc;
    public AppealRepository(NamedParameterJdbcTemplate jdbc){this.jdbc=jdbc;}
    public Optional<Row> find(long id,boolean lock){return jdbc.query("select * from content_appeals where id=:id"+(lock?" for update":""),Map.of("id",id),this::row).stream().findFirst();}
    public Optional<Row> byDecision(long decision){return jdbc.query("select * from content_appeals where decision_id=:id",Map.of("id",decision),this::row).stream().findFirst();}
    public Optional<Event> replay(long actor,String key){return jdbc.query("select * from content_appeal_events where actor_id=:actor and command_key=:key",Map.of("actor",actor,"key",key),this::eventRow).stream().findFirst();}
    public Optional<Event> event(long id){return jdbc.query("select * from content_appeal_events where id=:id",Map.of("id",id),this::eventRow).stream().findFirst();}
    public List<Event> events(long appeal){return jdbc.query("select * from content_appeal_events where appeal_id=:id order by appeal_revision,id",Map.of("id",appeal),this::eventRow);}
    public Row insert(long decision,long owner,String reason,Instant now){var p=new MapSqlParameterSource().addValue("decision",decision).addValue("owner",owner).addValue("reason",reason).addValue("now",Timestamp.from(now));var key=new GeneratedKeyHolder();jdbc.update("insert into content_appeals(decision_id,owner_id,reason,status,revision,created_at,updated_at) values(:decision,:owner,:reason,'SUBMITTED',0,:now,:now)",p,key,new String[]{"id"});return find(Objects.requireNonNull(key.getKey()).longValue(),true).orElseThrow();}
    public Event addEvent(Row appeal,long actor,String key,String fingerprint,String before,String after,String reason,String note,Long restoration,Instant now){var p=new MapSqlParameterSource().addValue("appeal",appeal.id()).addValue("revision",before==null?0:appeal.revision()+1).addValue("actor",actor).addValue("key",key).addValue("hash",fingerprint).addValue("before",before).addValue("after",after).addValue("reason",reason).addValue("note",note).addValue("restore",restoration).addValue("now",Timestamp.from(now));var generated=new GeneratedKeyHolder();jdbc.update("insert into content_appeal_events(appeal_id,appeal_revision,actor_id,command_key,command_fingerprint,status_before,status_after,public_reason,private_note,restoration_decision_id,created_at) values(:appeal,:revision,:actor,:key,:hash,:before,:after,:reason,:note,:restore,:now)",p,generated,new String[]{"id"});return event(Objects.requireNonNull(generated.getKey()).longValue()).orElseThrow();}
    public void reviewed(Row row,String status,Instant now){jdbc.update("update content_appeals set status=:status,revision=revision+1,updated_at=:now where id=:id",Map.of("id",row.id(),"status",status,"now",Timestamp.from(now)));}
    private String condition(Long owner,String status){return " where 1=1"+(owner==null?"":" and owner_id=:owner")+(status==null?"":" and status=:status");}
    private MapSqlParameterSource params(Long owner,String status){return new MapSqlParameterSource().addValue("owner",owner).addValue("status",status);}
    public long count(Long owner,String status){return Objects.requireNonNull(jdbc.queryForObject("select count(*) from content_appeals"+condition(owner,status),params(owner,status),Long.class));}
    public List<Row> list(Long owner,String status,int page,int size){var p=params(owner,status).addValue("size",size).addValue("offset",(long)page*size);return jdbc.query("select * from content_appeals"+condition(owner,status)+" order by id desc limit :size offset :offset",p,this::row);}
    public Map<String,Long> statusCounts(){
        Map<String,Long> counts=new HashMap<>();
        jdbc.query("select status, count(*) as total from content_appeals group by status",Map.of(),rs->{
            counts.put(rs.getString("status"),rs.getLong("total"));
        });
        return counts;
    }
    private String adminJoinCondition(String status,String targetType,String pattern){
        StringBuilder sb=new StringBuilder("""
                 from content_appeals ca
                 join enforcement_decisions ed on ed.id = ca.decision_id
                 join enforcement_cases ec on ec.id = ed.case_id
                 join users u on u.id = ca.owner_id
                 where 1 = 1
                """);
        if(status!=null)sb.append(" and ca.status = :status");
        if(targetType!=null)sb.append(" and ec.target_type = :targetType");
        if(pattern!=null){
            sb.append("""
                 and (cast(ca.id as char(32)) like :pattern escape '!'
                      or cast(coalesce(ec.post_id, ec.comment_id) as char(32)) like :pattern escape '!'
                      or lower(u.display_name) like :pattern escape '!'
                      or lower(u.email) like :pattern escape '!'
                      or lower(ca.reason) like :pattern escape '!')
                """);
        }
        return sb.toString();
    }
    public long adminCount(String status,String targetType,String pattern){
        var p=new MapSqlParameterSource().addValue("status",status).addValue("targetType",targetType).addValue("pattern",pattern);
        return Objects.requireNonNull(jdbc.queryForObject("select count(*)"+adminJoinCondition(status,targetType,pattern),p,Long.class));
    }
    public List<Row> adminList(String status,String targetType,String pattern,int page,int size){
        var p=new MapSqlParameterSource().addValue("status",status).addValue("targetType",targetType).addValue("pattern",pattern)
                .addValue("size",size).addValue("offset",(long)page*size);
        return jdbc.query("select ca.*"+adminJoinCondition(status,targetType,pattern)+" order by ca.id desc limit :size offset :offset",p,this::row);
    }
    private Row row(ResultSet r,int n)throws SQLException{return new Row(r.getLong("id"),r.getLong("decision_id"),r.getLong("owner_id"),r.getString("reason"),r.getString("status"),r.getLong("revision"),r.getTimestamp("created_at").toInstant(),r.getTimestamp("updated_at").toInstant());}
    private Event eventRow(ResultSet r,int n)throws SQLException{return new Event(r.getLong("id"),r.getLong("appeal_id"),r.getLong("appeal_revision"),r.getLong("actor_id"),r.getString("command_key"),r.getString("command_fingerprint"),r.getString("status_before"),r.getString("status_after"),r.getString("public_reason"),r.getString("private_note"),r.getObject("restoration_decision_id")==null?null:r.getLong("restoration_decision_id"),r.getTimestamp("created_at").toInstant());}
}
