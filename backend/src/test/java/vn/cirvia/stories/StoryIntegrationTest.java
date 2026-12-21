package vn.cirvia.stories;

import com.fasterxml.jackson.databind.*;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.file.*;
import java.security.MessageDigest;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicReference;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.SpyBean;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.*;
import org.springframework.test.web.servlet.*;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import vn.cirvia.chat.media.PrivateMediaFacade;
import vn.cirvia.stories.service.*;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Real JWT/session, image bytes, transactions and database. The clock alone is controlled. */
@SpringBootTest(properties={"app.bootstrap.seed-demo=false","app.chat.cleanup-enabled=false","app.stories.cleanup-enabled=false",
        "app.moderation.enabled=false","spring.flyway.enabled=false","logging.level.root=WARN","debug=false"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE) @ActiveProfiles("test") @TestInstance(TestInstance.Lifecycle.PER_CLASS)
class StoryIntegrationTest {
    @Autowired MockMvc mvc; @Autowired ObjectMapper json; @Autowired JdbcTemplate jdbc;
    @Autowired UserRepository users; @Autowired PasswordEncoder encoder;
    @Autowired StoryCleanupService cleanup; @Autowired StoryMediaService media;
    @SpyBean StoryClock clock; @SpyBean PrivateMediaFacade files;
    final AtomicReference<Instant> time=new AtomicReference<>(); String hash; byte[] image;
    record Actor(long id,String token) { @Override public String toString() { return "Actor[redacted]"; } }
    @DynamicPropertySource static void isolation(DynamicPropertyRegistry p) {
        p.add("app.chat.private-media-root",()->Path.of(System.getProperty("java.io.tmpdir"),"t317-story-private").toString());
        p.add("app.chat.ffprobe-path",()->System.getenv().getOrDefault("T27_FFPROBE_PATH",""));
        p.add("app.chat.ffmpeg-path",()->System.getenv().getOrDefault("T27_FFMPEG_PATH",""));
        String url=System.getenv("T317_MYSQL_URL");
        if (url==null || url.isBlank()) p.add("spring.datasource.url",()->"jdbc:h2:mem:stories_t317;MODE=MySQL;DB_CLOSE_DELAY=-1");
        else {
            if (!url.matches("jdbc:mysql://(?:localhost|127[.]0[.]0[.]1):[0-9]+/cirvia_t317_validation_[a-zA-Z0-9_]+(?:[?].*)?")) throw new IllegalStateException("Isolated Story schema required");
            p.add("spring.datasource.url",()->url); p.add("spring.datasource.username",()->System.getenv("T317_MYSQL_USER"));
            p.add("spring.datasource.password",()->System.getenv("T317_MYSQL_PASSWORD")); p.add("spring.datasource.driver-class-name",()->"com.mysql.cj.jdbc.Driver");
            p.add("spring.jpa.hibernate.ddl-auto",()->"validate"); p.add("spring.jpa.properties.hibernate.dialect",()->"");
        }
    }
    @BeforeAll void fixtures() throws Exception {
        hash=encoder.encode("StoryFixture@2026!"); var out=new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(6,4,BufferedImage.TYPE_INT_RGB),"png",out); image=out.toByteArray();
    }
    @BeforeEach void currentTime() { reset(clock,files); time.set(Instant.now().truncatedTo(java.time.temporal.ChronoUnit.MICROS)); doAnswer(call -> time.get()).when(clock).now(); }
    @AfterEach void resetFakes() { reset(files,clock); }
    Actor actor() throws Exception { return actor(UserRole.USER); }
    Actor actor(UserRole role) throws Exception {
        String email="story-"+UUID.randomUUID()+"@fixture.invalid";
        var user=users.saveAndFlush(new User(email,hash,"Story test",role));
        var login=call(null,body("/api/v1/auth/login",Map.of("email",email,"password","StoryFixture@2026!")),200);
        return new Actor(user.getId(),login.path("token").asText());
    }
    MvcResult perform(Actor a,MockHttpServletRequestBuilder request,int status) throws Exception {
        if (a!=null) request.header("Authorization","Bearer "+a.token());
        var result=mvc.perform(request).andReturn();
        assertEquals(status,result.getResponse().getStatus(),()->"Story status mismatch; private response omitted; exception="+
                (result.getResolvedException()==null?"none":result.getResolvedException().getClass().getSimpleName()));
        return result;
    }
    JsonNode call(Actor a,MockHttpServletRequestBuilder request,int status) throws Exception {
        var result=perform(a,request,status).getResponse().getContentAsByteArray(); return result.length==0?json.nullNode():json.readTree(result);
    }
    MockHttpServletRequestBuilder body(String path,Object value) throws Exception { return post(path).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(value)); }
    void friends(Actor a,Actor b) throws Exception {
        var invite=call(a,body("/api/v1/friends/requests",Map.of("receiverId",b.id())),201);
        call(b,body("/api/v1/friends/requests/"+invite.path("requestId").asLong()+"/accept",Map.of("version",invite.path("version").asLong())),200);
    }
    Map<String,Object> init(String key,String type,String mime,int size) { return Map.of("clientUploadId",key,"type",type,"mimeType",mime,"sizeBytes",size); }
    long ready(Actor a) throws Exception { return ready(a,"IMAGE","image/png",image); }
    long ready(Actor a,String type,String mime,byte[] bytes) throws Exception {
        long id=call(a,body("/api/v1/stories/uploads",init(UUID.randomUUID().toString(),type,mime,bytes.length)),201).path("id").asLong();
        call(a,upload(id,mime,bytes),200); return id;
    }
    MockHttpServletRequestBuilder upload(long id,String mime,byte[] bytes) throws Exception {
        return put("/api/v1/stories/uploads/"+id+"/content").contentType(mime).header("Content-Length",bytes.length)
                .header("X-Content-SHA256",HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes))).content(bytes);
    }
    Map<String,Object> publish(long upload,String key) { return Map.of("clientStoryId",key,"uploadId",upload,"caption","Tiếng Việt 👩🏽‍💻 ❤️"); }
    long story(Actor a) throws Exception { return call(a,body("/api/v1/stories",publish(ready(a),UUID.randomUUID().toString())),201).path("id").asLong(); }
    String path(long id) { return "/api/v1/stories/"+id; }
    Map<String,Object> reply(String key) { return Map.of("clientMessageId",key,"body","Trả lời riêng tư 👨‍👩‍👧‍👦"); }
    long count(String table) { return jdbc.queryForObject("select count(*) from "+table,Long.class); }

    @Test void publishUsesServerExpiryPrivateBytesSeenAndHonestPaginatedFeed() throws Exception {
        var a=actor(); var b=actor(); var c=actor(); var admin=actor(UserRole.ADMIN); friends(a,b); long id=story(a);
        var detail=call(b,get(path(id)),200);
        assertEquals(Duration.ofHours(24),Duration.between(Instant.parse(detail.path("createdAt").asText()),Instant.parse(detail.path("expiresAt").asText())));
        assertEquals("Tiếng Việt 👩🏽‍💻 ❤️",detail.path("caption").asText()); assertFalse(detail.has("email")); assertFalse(detail.path("media").has("storageKey"));
        assertEquals(path(id)+"/content",detail.path("media").path("contentPath").asText()); assertTrue(detail.path("seenCount").isNull());
        assertArrayEquals(image,perform(b,get(path(id)+"/content"),200).getResponse().getContentAsByteArray());
        var partial=perform(b,get(path(id)+"/content").header("Range","bytes=0-7"),206).getResponse(); assertEquals(8,partial.getContentAsByteArray().length);
        assertTrue(partial.getHeader("Cache-Control").contains("private")); assertTrue(partial.getHeader("Cache-Control").contains("no-store"));
        assertEquals("nosniff",partial.getHeader("X-Content-Type-Options")); perform(b,get(path(id)+"/content").header("Range","bytes=999999-"),416);
        perform(b,get(path(id)+"/content").header("If-Range","anything").header("Range","bytes=0-7"),200);
        assertEquals(String.valueOf(image.length),perform(b,head(path(id)+"/content"),200).getResponse().getHeader("Content-Length"));
        for (var outsider:List.of(c,admin)) {
            var denied=call(outsider,get(path(id)),404); assertEquals("STORY_UNAVAILABLE",denied.path("code").asText());
            perform(outsider,get(path(id)+"/content"),404); perform(outsider,post(path(id)+"/views"),404);
        }
        perform(null,get(path(id)+"/content"),401);
        perform(a,post(path(id)+"/views"),204); assertEquals(0,call(a,get(path(id)),200).path("seenCount").asInt());
        perform(b,post(path(id)+"/views"),204); perform(b,post(path(id)+"/views"),204);
        assertEquals(1,call(a,get(path(id)),200).path("seenCount").asInt()); assertTrue(call(b,get(path(id)),200).path("seen").asBoolean());
        var feed=call(b,get("/api/v1/stories/feed").param("limit","1"),200); assertEquals(a.id(),feed.path("items").get(0).path("author").path("userId").asLong());
        var d=actor(); friends(b,d); story(d);
        var first=call(b,get("/api/v1/stories/feed").param("limit","1"),200);
        assertEquals(d.id(),first.path("items").get(0).path("author").path("userId").asLong()); assertFalse(first.path("nextCursor").isNull());
        var second=call(b,get("/api/v1/stories/feed").param("limit","1").param("cursor",first.path("nextCursor").asText()),200);
        assertEquals(a.id(),second.path("items").get(0).path("author").path("userId").asLong());
        assertEquals(0,call(c,get("/api/v1/stories/feed"),200).path("items").size());
        perform(b,get("/api/v1/stories/feed").param("cursor","not-cursor"),400);
    }
    @Test void replyIsAtomicCanonicalIdempotentPrivateAndRemainsHistoryAfterExpiry() throws Exception {
        var a=actor(); var b=actor(); var c=actor(); friends(a,b); long id=story(a); String key=UUID.randomUUID().toString();
        long conversations=count("chat_conversations"); var sent=call(b,body(path(id)+"/replies",reply(key)),201);
        assertEquals(conversations+1,count("chat_conversations")); long cid=sent.path("conversationId").asLong(),mid=sent.path("id").asLong();
        assertEquals("STORY_REPLY",sent.path("type").asText()); assertEquals(id,sent.path("storyId").asLong()); assertTrue(sent.path("attachment").isNull()); assertTrue(sent.path("sharedPostId").isNull());
        assertEquals(mid,call(b,body(path(id)+"/replies",reply(key)),200).path("id").asLong());
        assertEquals(1,call(a,get("/api/v1/conversations/"+cid),200).path("unreadCount").asInt());
        var preview=call(a,get("/api/v1/conversations/"+cid+"/story-replies").param("messageIds",""+mid),200).get(0);
        assertTrue(preview.path("available").asBoolean()); perform(c,get("/api/v1/conversations/"+cid+"/story-replies").param("messageIds",""+mid),404);
        perform(b,body(path(id)+"/replies",Map.of("clientMessageId",key,"body","Different")),409);
        time.set(time.get().plus(Duration.ofHours(24)));
        perform(b,get(path(id)),404); perform(b,get(path(id)+"/content"),404); perform(b,body(path(id)+"/replies",reply(UUID.randomUUID().toString())),404);
        assertEquals(mid,call(b,body(path(id)+"/replies",reply(key)),200).path("id").asLong());
        var expired=call(b,get("/api/v1/conversations/"+cid+"/story-replies").param("messageIds",""+mid),200).get(0);
        assertFalse(expired.path("available").asBoolean()); assertTrue(expired.path("story").isNull());
        assertEquals("Trả lời riêng tư 👨‍👩‍👧‍👦",call(a,get("/api/v1/conversations/"+cid+"/messages"),200).path("content").get(0).path("body").asText());
    }
    @Test void expiredOrSelfOrNonfriendReplyRollsBackWithoutAnEmptyConversation() throws Exception {
        var a=actor(); var b=actor(); var c=actor(); friends(a,b); long id=story(a); long before=count("chat_conversations");
        perform(a,body(path(id)+"/replies",reply(UUID.randomUUID().toString())),404);
        perform(c,body(path(id)+"/replies",reply(UUID.randomUUID().toString())),404);
        time.set(time.get().plus(Duration.ofHours(24))); perform(b,body(path(id)+"/replies",reply(UUID.randomUUID().toString())),404);
        assertEquals(before,count("chat_conversations"));
    }
    @Test void blockUnfriendAndInactiveAuthorInvalidateDetailMediaSeenReplyAndChatPreview() throws Exception {
        for (String mode:List.of("block","unfriend","inactive")) {
            var a=actor(); var b=actor(); friends(a,b); long id=story(a); var sent=call(b,body(path(id)+"/replies",reply(UUID.randomUUID().toString())),201);
            if (mode.equals("block")) perform(a,post("/api/v1/users/"+b.id()+"/block"),200);
            else if (mode.equals("unfriend")) jdbc.update("update friendships set status='REMOVED' where user_low_id=? and user_high_id=?",Math.min(a.id(),b.id()),Math.max(a.id(),b.id()));
            else jdbc.update("update users set status='SUSPENDED' where id=?",a.id());
            perform(b,get(path(id)),404); perform(b,get(path(id)+"/content"),404); perform(b,post(path(id)+"/views"),404);
            perform(b,body(path(id)+"/replies",reply(UUID.randomUUID().toString())),404);
            var preview=call(b,get("/api/v1/conversations/"+sent.path("conversationId").asLong()+"/story-replies").param("messageIds",sent.path("id").asText()),200).get(0);
            assertFalse(preview.path("available").asBoolean()); assertTrue(preview.path("story").isNull());
            assertEquals(0,call(b,get("/api/v1/stories/feed"),200).path("items").size());
        }
    }
    @Test void streamingStopsAtTheExactServerDeadlineEvenIfAResourceWasAlreadyAuthorized() throws Exception {
        var a=actor(); long id=story(a); var content=media.content(a.id(),id);
        try (var stream=content.resource().getInputStream()) {
            assertTrue(stream.read()>=0); time.set(time.get().plus(Duration.ofHours(24)));
            assertThrows(IOException.class,stream::read); assertThrows(IOException.class,()->stream.skip(1));
        }
        assertThrows(IOException.class,()->content.resource().getInputStream());
        assertEquals(0,call(a,get("/api/v1/stories/feed"),200).path("own").path("stories").size());
    }
    @Test void uploadAndPublishReplayClaimOwnershipExpiryAndStrictShape() throws Exception {
        var a=actor(); var b=actor(); String key=UUID.randomUUID().toString(); var request=init(key,"IMAGE","image/png",image.length);
        long file=call(a,body("/api/v1/stories/uploads",request),201).path("id").asLong();
        assertEquals(file,call(a,body("/api/v1/stories/uploads",request),200).path("id").asLong());
        perform(b,upload(file,"image/png",image),404); perform(b,get("/api/v1/stories/uploads/"+file),404);
        perform(a,upload(file,"image/png",image),200); perform(a,upload(file,"image/png",image),200);
        var publish=publish(file,UUID.randomUUID().toString()); long id=call(a,body("/api/v1/stories",publish),201).path("id").asLong();
        assertEquals(id,call(a,body("/api/v1/stories",publish),200).path("id").asLong());
        perform(a,body("/api/v1/stories",publish(file,UUID.randomUUID().toString())),409); perform(b,body("/api/v1/stories",publish(file,UUID.randomUUID().toString())),404);
        var unknown=new HashMap<String,Object>(publish); unknown.put("expiresAt",Instant.MAX.toString()); perform(a,body("/api/v1/stories",unknown),400);
        perform(a,body("/api/v1/stories/uploads",init(key,"VIDEO","video/mp4",10)),409);
        long expired=ready(a); time.set(time.get().plus(Duration.ofHours(1))); perform(a,body("/api/v1/stories",publish(expired,UUID.randomUUID().toString())),409);
        assertEquals("EXPIRED",call(a,get("/api/v1/stories/uploads/"+expired),200).path("status").asText());
    }
    @Test void quotasCountFailedDeletedUploadsAndActiveStories() throws Exception {
        var a=actor(); var b=actor();
        for (int i=0;i<10;i++) perform(a,body("/api/v1/stories/uploads",init(UUID.randomUUID().toString(),"IMAGE","image/png",image.length)),201);
        perform(a,body("/api/v1/stories/uploads",init(UUID.randomUUID().toString(),"IMAGE","image/png",image.length)),429);
        var ids=new ArrayList<Long>(); for (int i=0;i<5;i++) ids.add(story(b));
        long extra=ready(b); var pending=publish(extra,UUID.randomUUID().toString()); perform(b,body("/api/v1/stories",pending),429);
        perform(b,delete(path(ids.get(0))),204); perform(b,body("/api/v1/stories",pending),201);
        assertEquals(5,call(b,get("/api/v1/stories/feed"),200).path("own").path("stories").size());
    }
    @Test void corruptWrongTypeOversizedBytesAndForgedStoryMessagesFailClosed() throws Exception {
        var a=actor(); var b=actor(); friends(a,b);
        for (var declaration:List.of(init(UUID.randomUUID().toString(),"AUDIO","audio/mp4",10),init(UUID.randomUUID().toString(),"VIDEO","audio/mp4",10))) perform(a,body("/api/v1/stories/uploads",declaration),415);
        perform(a,body("/api/v1/stories/uploads",init(UUID.randomUUID().toString(),"VIDEO","video/mp4",10485761)),413);
        long id=call(a,body("/api/v1/stories/uploads",init(UUID.randomUUID().toString(),"IMAGE","image/png",image.length)),201).path("id").asLong();
        perform(a,upload(id,"image/png",new byte[image.length]),415); assertEquals("FAILED",call(a,get("/api/v1/stories/uploads/"+id),200).path("status").asText());
        long cid=call(a,body("/api/v1/conversations",Map.of("recipientId",b.id())),201).path("id").asLong();
        perform(a,body("/api/v1/conversations/"+cid+"/messages",Map.of("type","STORY_REPLY","body","Forged","clientMessageId",UUID.randomUUID().toString())),400);
        perform(a,body("/api/v1/stories",publish(ready(a),"not-uuid")),400);
    }
    @Test void cleanupRetainsFailedKeysAndPurgesOnlyStoryPointersAfterThirtyDays() throws Exception {
        var a=actor(); var b=actor(); friends(a,b); long id=story(a);
        var sent=call(b,body(path(id)+"/replies",reply(UUID.randomUUID().toString())),201); long mid=sent.path("id").asLong();
        String key=jdbc.queryForObject("select u.storage_key from story_uploads u join stories s on u.id=s.upload_id where s.id=?",String.class,id);
        perform(b,delete(path(id)),404); perform(a,delete(path(id)),204); perform(a,delete(path(id)),204); perform(b,get(path(id)+"/content"),404);
        doReturn(false).when(files).discard(key); cleanup.cleanup();
        assertEquals(key,jdbc.queryForObject("select u.storage_key from story_uploads u join stories s on u.id=s.upload_id where s.id=?",String.class,id));
        reset(files); cleanup.cleanup(); assertNull(jdbc.queryForObject("select u.storage_key from story_uploads u join stories s on u.id=s.upload_id where s.id=?",String.class,id));
        time.set(time.get().plus(Duration.ofDays(31))); cleanup.cleanup();
        assertEquals(0,jdbc.queryForObject("select count(*) from stories where id=?",Integer.class,id));
        assertNull(jdbc.queryForObject("select story_id from chat_messages where id=?",Long.class,mid));
        assertEquals("Trả lời riêng tư 👨‍👩‍👧‍👦",jdbc.queryForObject("select body from chat_messages where id=?",String.class,mid));
        assertFalse(call(b,get("/api/v1/conversations/"+sent.path("conversationId").asLong()+"/story-replies").param("messageIds",""+mid),200).get(0).path("available").asBoolean());
    }
    @Test void concurrentViewAckAndSameKeyReplyRemainUnique() throws Exception {
        var a=actor(); var b=actor(); friends(a,b); long id=story(a); String key=UUID.randomUUID().toString();
        var pool=Executors.newFixedThreadPool(3);
        try {
            var views=pool.invokeAll(List.of(() -> perform(b,post(path(id)+"/views"),204),() -> perform(b,post(path(id)+"/views"),204)));
            for (var result:views) result.get(15,TimeUnit.SECONDS);
            var replies=pool.invokeAll(List.<Callable<MvcResult>>of(() -> mvc.perform(body(path(id)+"/replies",reply(key)).header("Authorization","Bearer "+b.token())).andReturn(),
                    () -> mvc.perform(body(path(id)+"/replies",reply(key)).header("Authorization","Bearer "+b.token())).andReturn()));
            var statuses=new TreeSet<Integer>(); for (var result:replies) statuses.add(result.get(15,TimeUnit.SECONDS).getResponse().getStatus());
            assertEquals(Set.of(200,201),statuses); assertEquals(1,jdbc.queryForObject("select count(*) from story_views where story_id=?",Integer.class,id));
            assertEquals(1,jdbc.queryForObject("select count(*) from chat_messages where story_id=?",Integer.class,id));
        } finally { pool.shutdownNow(); }
    }
    @Test void leaseExpiryDuringValidationCannotPublishAStaleGeneration() throws Exception {
        var a=actor(); long id=call(a,body("/api/v1/stories/uploads",init(UUID.randomUUID().toString(),"IMAGE","image/png",image.length)),201).path("id").asLong();
        doAnswer(invocation -> { var result=invocation.callRealMethod(); time.set(time.get().plus(Duration.ofMinutes(6))); return result; })
                .when(files).receiveStory(anyString(),any(InputStream.class),anyLong(),anyString(),anyString(),anyString());
        perform(a,upload(id,"image/png",image),409); assertEquals("FAILED",call(a,get("/api/v1/stories/uploads/"+id),200).path("status").asText());
        perform(a,body("/api/v1/stories",publish(id,UUID.randomUUID().toString())),409);
    }
    @Test void nativeVideoAndV17ConstraintsAreValidatedWhenRunningTheApprovedDatabaseSuite() throws Exception {
        if (System.getenv("T317_MYSQL_URL")==null) return; // native checks run again on the isolated migrated MariaDB, never the main schema
        var a=actor();
        byte[] video=Files.readAllBytes(Path.of(System.getenv("T27_VIDEO_FIXTURE"))); long file=ready(a,"VIDEO","video/mp4",video);
        long id=call(a,body("/api/v1/stories",publish(file,UUID.randomUUID().toString())),201).path("id").asLong();
        assertEquals("VIDEO",call(a,get(path(id)),200).path("media").path("type").asText());
        byte[] longVideo=Files.readAllBytes(Path.of(System.getenv("T317_LONG_VIDEO_FIXTURE")));
        long bad=call(a,body("/api/v1/stories/uploads",init(UUID.randomUUID().toString(),"VIDEO","video/mp4",longVideo.length)),201).path("id").asLong();
        perform(a,upload(bad,"video/mp4",longVideo),415);
        for (String assignment:List.of("duration_ms=null","duration_ms=15001","width=null","video_codec=null","declared_size_bytes=10485761")) {
            assertThrows(org.springframework.dao.DataAccessException.class,()->jdbc.update("update story_uploads set "+assignment+" where id=?",file));
        }
        assertThrows(org.springframework.dao.DataAccessException.class,()->jdbc.update("update stories set expires_at=created_at where id=?",id));
        var b=actor(); friends(a,b); long mid=call(b,body(path(id)+"/replies",reply(UUID.randomUUID().toString())),201).path("id").asLong();
        assertThrows(org.springframework.dao.DataAccessException.class,()->jdbc.update("update chat_messages set body=null where id=?",mid));
        assertThrows(org.springframework.dao.DataAccessException.class,()->jdbc.update("update chat_messages set message_type='TEXT' where id=?",mid));
    }
}
