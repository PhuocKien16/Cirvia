package vn.cirvia.notifications.repository;
import java.sql.*;
import java.time.Instant;
import java.util.*;
import org.springframework.jdbc.core.namedparam.*;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Repository;
@Repository public class ContentNotificationRepository {
    public record Row(long id,long recipientId,Long decisionId,Long appealEventId,String type,Instant createdAt,Instant readAt){}
    private final NamedParameterJdbcTemplate jdbc;
    public ContentNotificationRepository(NamedParameterJdbcTemplate jdbc){this.jdbc=jdbc;}
    public long insert(long recipient,Long decision,Long event,String type,Instant at){var p=new MapSqlParameterSource().addValue("recipient",recipient).addValue("decision",decision).addValue("event",event).addValue("type",type).addValue("at",Timestamp.from(at));var key=new GeneratedKeyHolder();jdbc.update("insert into content_notifications(recipient_id,decision_id,appeal_event_id,type,template_version,created_at) values(:recipient,:decision,:event,:type,1,:at)",p,key,new String[]{"id"});return Objects.requireNonNull(key.getKey()).longValue();}
    public Optional<Row> find(long id){return jdbc.query("select * from content_notifications where id=:id",Map.of("id",id),this::row).stream().findFirst();}
    public long count(long user,boolean unread){return Objects.requireNonNull(jdbc.queryForObject("select count(*) from content_notifications where recipient_id=:user"+(unread?" and read_at is null":""),Map.of("user",user),Long.class));}
    public List<Row> list(long user,int page,int size){return jdbc.query("select * from content_notifications where recipient_id=:user order by id desc limit :size offset :offset",Map.of("user",user,"size",size,"offset",(long)page*size),this::row);}
    public boolean mark(long user,long id,Instant now){return jdbc.update("update content_notifications set read_at=coalesce(read_at,:now) where id=:id and recipient_id=:user",Map.of("id",id,"user",user,"now",Timestamp.from(now)))>0;}
    private Row row(ResultSet r,int n)throws SQLException{return new Row(r.getLong("id"),r.getLong("recipient_id"),r.getObject("decision_id")==null?null:r.getLong("decision_id"),r.getObject("appeal_event_id")==null?null:r.getLong("appeal_event_id"),r.getString("type"),r.getTimestamp("created_at").toInstant(),r.getTimestamp("read_at")==null?null:r.getTimestamp("read_at").toInstant());}
}
