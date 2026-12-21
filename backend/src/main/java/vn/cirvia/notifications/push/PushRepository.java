package vn.cirvia.notifications.push;
import java.sql.*;
import java.time.*;
import java.util.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import vn.cirvia.notifications.push.PushModels.*;

@Repository public class PushRepository {
 private final JdbcTemplate db;
 public PushRepository(JdbcTemplate db){this.db=db;}
 public boolean ready(){try{for(String table:List.of("push_device_tokens","push_events","push_deliveries"))db.queryForList("select id from "+table+" where 1=0");return true;}catch(org.springframework.dao.DataAccessException missing){return false;}}
 private static final java.time.format.DateTimeFormatter SQL_TIME=java.time.format.DateTimeFormatter.ofPattern("uuuu-MM-dd HH:mm:ss.SSSSSS").withZone(ZoneOffset.UTC);
 // Connector/J sees MariaDB's 5.5.5 compatibility prefix and drops fractional seconds
 // from Timestamp bindings. Bind exact UTC text; read with the same explicit calendar.
 // Six digits also prevent TIMESTAMP(6) rounding a new delivery into the future.
 static String ts(Instant at){return at==null?null:SQL_TIME.format(at);}
 static Instant instant(ResultSet r,String k)throws SQLException{var v=r.getTimestamp(k,Calendar.getInstance(TimeZone.getTimeZone("UTC")));return v==null?null:v.toInstant();}
 static Long nullable(ResultSet r,String k)throws SQLException{long v=r.getLong(k);return r.wasNull()?null:v;}
 private Device deviceRow(ResultSet r,int i)throws SQLException{return new Device(r.getLong("id"),r.getString("installation_id"),r.getString("token_hash"),r.getString("raw_token"),r.getLong("user_id"),r.getString("session_hash"),instant(r,"session_expires_at"),r.getLong("generation"),r.getBoolean("enabled"));}
 private Event eventRow(ResultSet r,int i)throws SQLException{return new Event(r.getLong("id"),r.getString("event_key"),r.getString("kind"),r.getLong("recipient_id"),nullable(r,"actor_id"),r.getLong("source_id"),nullable(r,"post_id"),nullable(r,"comment_id"),nullable(r,"conversation_id"),instant(r,"created_at"),instant(r,"read_at"));}
 public Optional<Device> device(long id){return db.query("select * from push_device_tokens where id=?",this::deviceRow,id).stream().findFirst();}
 public void register(String installation,String hash,String raw,long user,String session,Instant expires){
  // One physical token cannot remain assigned to two installations/accounts after local reset.
  var conflicts=db.query("select * from push_device_tokens where token_hash=? and installation_id<>? for update",this::deviceRow,hash,installation);
  for(var old:conflicts)db.update("update push_device_tokens set enabled=false,raw_token='',token_hash=?,generation=generation+1 where id=?",vn.cirvia.enforcement.service.EnforcementService.hash("retired",old.id(),UUID.randomUUID()),old.id());
  Instant now=Instant.now();
  // Preserve the start of this ownership/generation across idempotent heartbeats.
  // Otherwise app resume excludes committed events still awaiting expansion.
  // Evaluate identity before assignments (MySQL evaluates UPDATE left to right).
  db.update("insert into push_device_tokens(installation_id,token_hash,raw_token,user_id,session_hash,session_expires_at,generation,enabled,registered_at,created_at) values(?,?,?,?,?,?,1,true,?,?) on duplicate key update registered_at=case when user_id<>values(user_id) or session_hash<>values(session_hash) or token_hash<>values(token_hash) or enabled=false then values(registered_at) else registered_at end,generation=case when user_id<>values(user_id) or session_hash<>values(session_hash) or token_hash<>values(token_hash) or enabled=false then generation+1 else generation end,token_hash=values(token_hash),raw_token=values(raw_token),user_id=values(user_id),session_hash=values(session_hash),session_expires_at=values(session_expires_at),enabled=true",installation,hash,raw,user,session,ts(expires),ts(now),ts(now));
 }
 public void revoke(long owner,String installation,String session){db.update("update push_device_tokens set enabled=false,generation=generation+1 where installation_id=? and user_id=? and session_hash=? and enabled=true",installation,owner,session);}
 public void revokeSession(String hash){db.update("update push_device_tokens set enabled=false,generation=generation+1 where session_hash=? and enabled=true",hash);}
 public void revokeUser(long id){db.update("update push_device_tokens set enabled=false,generation=generation+1 where user_id=? and enabled=true",id);}
 public void invalidate(long id,long generation){db.update("update push_device_tokens set enabled=false,generation=generation+1 where id=? and generation=?",id,generation);}
 public long enqueue(String key,String kind,long recipient,Long actor,long source,Long post,Long comment,Long conversation,Instant now){
  db.update("insert ignore into push_events(event_key,kind,recipient_id,actor_id,source_id,post_id,comment_id,conversation_id,created_at,expanded) values(?,?,?,?,?,?,?,?,?,false)",key,kind,recipient,actor,source,post,comment,conversation,ts(now));
  return db.queryForObject("select id from push_events where event_key=?",Long.class,key);
 }
 public Optional<Event> event(long id){return db.query("select * from push_events where id=?",this::eventRow,id).stream().findFirst();}
 public List<Long> unexpanded(){return db.queryForList("select id from push_events where expanded=false order by id limit 20",Long.class);}
 public void expand(long id){
  var events=db.query("select * from push_events where id=? and expanded=false for update",this::eventRow,id);if(events.isEmpty())return;var e=events.get(0);
  for(var t:db.query("select * from push_device_tokens where user_id=? and enabled=true and session_expires_at>? and registered_at<=?",this::deviceRow,e.recipient(),ts(Instant.now()),ts(e.at())))
   db.update("insert ignore into push_deliveries(event_id,token_id,token_generation,status,attempts,next_at) values(?,?,?,'PENDING',0,?)",e.id(),t.id(),t.generation(),ts(Instant.now()));
  db.update("update push_events set expanded=true where id=?",id);
 }
 public List<Delivery> due(){return db.query("select id,event_id,token_id,token_generation,attempts from push_deliveries where attempts<5 and ((status='PENDING' and next_at<=?) or (status='SENDING' and lease_until<=?)) order by id limit 20",(r,i)->new Delivery(r.getLong(1),r.getLong(2),r.getLong(3),r.getLong(4),r.getInt(5)),ts(Instant.now()),ts(Instant.now()));}
 public boolean claim(Delivery d){Instant now=Instant.now();return db.update("update push_deliveries set status='SENDING',attempts=attempts+1,lease_until=? where id=? and attempts=? and ((status='PENDING' and next_at<=?) or (status='SENDING' and lease_until<=?))",ts(now.plusSeconds(180)),d.id(),d.attempts(),ts(now),ts(now))==1;}
 public void finish(Delivery d,String status,String code){db.update("update push_deliveries set status=?,last_code=?,lease_until=null,next_at=? where id=? and attempts=? and status='SENDING'",status,code,ts(Instant.now().plusSeconds(30L*(1L<<d.attempts()))),d.id(),d.attempts()+1);}
 public void exhausted(){db.update("update push_deliveries set status='DEAD',last_code='LEASE_EXHAUSTED',lease_until=null where status='SENDING' and attempts=5 and lease_until<?",ts(Instant.now()));}
 public void mark(long owner,long id){db.update("update push_events set read_at=coalesce(read_at,?) where id=? and recipient_id=? and kind in ('COMMENT','POST_REACTION','COMMENT_REACTION')",ts(Instant.now()),id,owner);}
 // Inbox projection applies visibility, active authors and blocks BEFORE count and pagination.
 private static final String ACTIVITY_FROM="""
  from push_events n join posts p on p.id=n.post_id join users u on u.id=n.actor_id join users pa on pa.id=p.author_id
  left join comments c on c.id=n.comment_id left join comments root on root.id=c.parent_comment_id
  left join users ca on ca.id=c.author_id left join users ra on ra.id=root.author_id
  where n.recipient_id=? and n.kind in ('COMMENT','POST_REACTION','COMMENT_REACTION')
  and p.visibility='PUBLISHED' and p.deleted_at is null and pa.status='ACTIVE' and u.status='ACTIVE'
  and (n.comment_id is null or (c.visibility='PUBLISHED' and c.deleted_at is null and ca.status='ACTIVE'
    and (root.id is null or (root.visibility='PUBLISHED' and root.deleted_at is null and ra.status='ACTIVE' and root.post_id=c.post_id and root.parent_comment_id is null))))
  and not exists(select 1 from user_blocks b where (b.blocker_id=n.recipient_id and b.blocked_id in (n.actor_id,p.author_id,c.author_id,root.author_id)) or (b.blocked_id=n.recipient_id and b.blocker_id in (n.actor_id,p.author_id,c.author_id,root.author_id)))
  and (n.kind='COMMENT' or (n.kind='POST_REACTION' and exists(select 1 from post_likes l where l.post_id=p.id and l.user_id=n.actor_id))
    or (n.kind='COMMENT_REACTION' and exists(select 1 from comment_reactions l where l.comment_id=c.id and l.user_id=n.actor_id)))
  """;
 public long activityCount(long viewer,boolean unread){return db.queryForObject("select count(*) "+ACTIVITY_FROM+(unread?" and n.read_at is null":""),Long.class,viewer);}
 public List<Event> activities(long viewer,int page,int size){return db.query("select n.* "+ACTIVITY_FROM+" order by n.created_at desc,n.id desc limit ? offset ?",this::eventRow,viewer,size,(long)page*size);}
 public boolean activityVisible(long viewer,long id){return db.queryForObject("select count(*) "+ACTIVITY_FROM+" and n.id=?",Long.class,viewer,id)==1;}
}
