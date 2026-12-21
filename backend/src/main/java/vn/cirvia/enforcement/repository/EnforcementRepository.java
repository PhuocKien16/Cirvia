package vn.cirvia.enforcement.repository;

import java.sql.*;
import java.time.Instant;
import java.util.*;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.namedparam.*;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Repository;
import vn.cirvia.enforcement.EnforcementModels.*;
import vn.cirvia.enforcement.policy.EnforcementPolicy.TargetType;

@Repository
public class EnforcementRepository {
    private final NamedParameterJdbcTemplate jdbc;
    public EnforcementRepository(NamedParameterJdbcTemplate jdbc){this.jdbc=jdbc;}
    public boolean hasCaseTable(){return Boolean.TRUE.equals(jdbc.getJdbcTemplate().execute((org.springframework.jdbc.core.ConnectionCallback<Boolean>) connection->{try(var tables=connection.getMetaData().getTables(connection.getCatalog(),null,"%",null)){while(tables.next())if("enforcement_cases".equalsIgnoreCase(tables.getString("TABLE_NAME")))return true;return false;}}));}
    public boolean ready(){try{for(String table:List.of("enforcement_cases","enforcement_decisions","content_appeals","content_appeal_events","content_notifications"))jdbc.getJdbcTemplate().queryForList("select id from "+table+" where 1=0");return true;}catch(DataAccessException failure){return false;}}
    public Optional<CaseRow> find(TargetType type,long target,boolean lock){String field=type==TargetType.POST?"post_id":"comment_id";return jdbc.query("select * from enforcement_cases where "+field+"=:target"+(lock?" for update":""),Map.of("target",target),this::row).stream().findFirst();}
    public Optional<CaseRow> byId(long id,boolean lock){return jdbc.query("select * from enforcement_cases where id=:id"+(lock?" for update":""),Map.of("id",id),this::row).stream().findFirst();}
    public CaseRow create(TargetType type,long target,long owner,Instant now){
        var p=new MapSqlParameterSource().addValue("type",type.name()).addValue("post",type==TargetType.POST?target:null).addValue("comment",type==TargetType.COMMENT?target:null).addValue("owner",owner).addValue("now",Timestamp.from(now));var key=new GeneratedKeyHolder();
        jdbc.update("insert into enforcement_cases(target_type,post_id,comment_id,owner_id,revision,deletion_state,created_at,updated_at) values(:type,:post,:comment,:owner,0,'NONE',:now,:now)",p,key,new String[]{"id"});return byId(Objects.requireNonNull(key.getKey()).longValue(),true).orElseThrow();
    }
    public Optional<Decision> replay(long actor,String key){return jdbc.query("select * from enforcement_decisions where actor_id=:actor and command_key=:key",Map.of("actor",actor,"key",key),this::decisionRow).stream().findFirst();}
    public Optional<Decision> decision(long id){return jdbc.query("select * from enforcement_decisions where id=:id",Map.of("id",id),this::decisionRow).stream().findFirst();}
    public Decision insert(CaseRow row,long actor,String key,String fingerprint,String action,String before,String after,String reason,String note,Long report,Long hide,Instant now){
        var p=new MapSqlParameterSource().addValue("case",row.id()).addValue("revision",row.revision()+1).addValue("actor",actor).addValue("key",key).addValue("fingerprint",fingerprint).addValue("action",action).addValue("before",before).addValue("after",after).addValue("reason",reason).addValue("note",note).addValue("report",report).addValue("hide",hide).addValue("now",Timestamp.from(now));var generated=new GeneratedKeyHolder();
        jdbc.update("insert into enforcement_decisions(case_id,case_revision,actor_id,command_key,command_fingerprint,action,visibility_before,visibility_after,public_reason,private_note,source_report_id,related_hide_decision_id,created_at) values(:case,:revision,:actor,:key,:fingerprint,:action,:before,:after,:reason,:note,:report,:hide,:now)",p,generated,new String[]{"id"});return decision(Objects.requireNonNull(generated.getKey()).longValue()).orElseThrow();
    }
    public void update(CaseRow row,Long activeHide,String deletion,Instant requested,Instant eligible,Instant now){
        var p=new MapSqlParameterSource().addValue("id",row.id()).addValue("revision",row.revision()+1).addValue("hide",activeHide).addValue("state",deletion).addValue("requested",requested==null?null:Timestamp.from(requested)).addValue("eligible",eligible==null?null:Timestamp.from(eligible)).addValue("now",Timestamp.from(now));
        jdbc.update("update enforcement_cases set revision=:revision,active_hide_decision_id=:hide,deletion_state=:state,deletion_requested_at=:requested,deletion_eligible_at=:eligible,updated_at=:now where id=:id",p);
    }
    public long historyCount(long caseId){return Objects.requireNonNull(jdbc.queryForObject("select count(*) from enforcement_decisions where case_id=:id",Map.of("id",caseId),Long.class));}
    public List<Decision> history(long id,int page,int size){return jdbc.query("select * from enforcement_decisions where case_id=:id order by id desc limit :size offset :offset",Map.of("id",id,"size",size,"offset",(long)page*size),this::decisionRow);}
    public long ownerCount(long owner){return Objects.requireNonNull(jdbc.queryForObject("select count(*) from enforcement_decisions d join enforcement_cases c on c.id=d.case_id where c.owner_id=:owner",Map.of("owner",owner),Long.class));}
    public List<Decision> ownerList(long owner,int page,int size){return jdbc.query("select d.* from enforcement_decisions d join enforcement_cases c on c.id=d.case_id where c.owner_id=:owner order by d.id desc limit :size offset :offset",Map.of("owner",owner,"size",size,"offset",(long)page*size),this::decisionRow);}
    private CaseRow row(ResultSet r,int n)throws SQLException {var type=TargetType.valueOf(r.getString("target_type"));return new CaseRow(r.getLong("id"),type,r.getLong(type==TargetType.POST?"post_id":"comment_id"),r.getLong("owner_id"),r.getLong("revision"),nullableLong(r,"active_hide_decision_id"),r.getString("deletion_state"),time(r,"deletion_requested_at"),time(r,"deletion_eligible_at"));}
    private Decision decisionRow(ResultSet r,int n)throws SQLException{return new Decision(r.getLong("id"),r.getLong("case_id"),r.getLong("case_revision"),r.getLong("actor_id"),r.getString("command_key"),r.getString("command_fingerprint"),r.getString("action"),r.getString("visibility_before"),r.getString("visibility_after"),r.getString("public_reason"),r.getString("private_note"),nullableLong(r,"source_report_id"),nullableLong(r,"related_hide_decision_id"),r.getTimestamp("created_at").toInstant());}
    private static Long nullableLong(ResultSet r,String name)throws SQLException{return r.getObject(name)==null?null:r.getLong(name);}
    private static Instant time(ResultSet r,String name)throws SQLException{return r.getTimestamp(name)==null?null:r.getTimestamp(name).toInstant();}
}
