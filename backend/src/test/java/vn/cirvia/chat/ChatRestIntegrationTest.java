package vn.cirvia.chat;

import com.fasterxml.jackson.databind.*;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.file.*;
import java.security.MessageDigest;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;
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
import vn.cirvia.auth.dto.LoginRequest;
import vn.cirvia.chat.media.ChatMediaInspector;
import vn.cirvia.chat.service.*;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.junit.jupiter.api.Assumptions.assumeTrue;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Actual JWT/session/filter -> controller -> service -> database, never a runtime mock repository. */
@SpringBootTest(properties={"app.bootstrap.seed-demo=false","app.chat.cleanup-delay-ms=86400000",
        "logging.level.org.hibernate.SQL=WARN","logging.level.org.springframework.security=WARN"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE)
@ActiveProfiles("test")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class ChatRestIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired PasswordEncoder encoder;
    @Autowired JdbcTemplate jdbc;
    @Autowired ChatMediaService media;
    @Autowired ChatAuthorization authorization;
    @Autowired vn.cirvia.chat.repository.ChatAttachmentRepository attachments;
    @Autowired vn.cirvia.chat.repository.ChatMessageRepository messageRows;
    @Autowired vn.cirvia.chat.media.PrivateChatStorage privateStorage;
    @Autowired org.springframework.transaction.PlatformTransactionManager transactions;
    @SpyBean ChatMediaInspector inspector;
    private String passwordHash;
    private final String runId=UUID.randomUUID().toString();
    private final AtomicInteger number=new AtomicInteger();
    private record Account(long id,String email,String token) {}
    @DynamicPropertySource
    static void databaseAndMedia(DynamicPropertyRegistry properties) {
        properties.add("app.chat.private-media-root",()->Path.of(System.getProperty("java.io.tmpdir"),"t27-private-media").toString());
        properties.add("app.chat.ffprobe-path",()->System.getenv().getOrDefault("T27_FFPROBE_PATH",""));
        properties.add("app.chat.ffmpeg-path",()->System.getenv().getOrDefault("T27_FFMPEG_PATH",""));
        String url=System.getenv("T27_MYSQL_URL");
        if (url!=null && !url.isBlank()) {
            if (!url.matches("jdbc:mysql://(?:localhost|127[.]0[.]0[.]1):[0-9]+/cirvia_t27_validation_[a-zA-Z0-9_]+(?:[?].*)?")) {
                throw new IllegalStateException("T27 integration tests require an isolated, explicitly named test schema");
            }
            properties.add("spring.datasource.url",()->url);
            properties.add("spring.datasource.username",()->System.getenv().getOrDefault("T27_MYSQL_USER","root"));
            properties.add("spring.datasource.password",()->System.getenv().getOrDefault("T27_MYSQL_PASSWORD",""));
            properties.add("spring.datasource.driver-class-name",()->"com.mysql.cj.jdbc.Driver");
            properties.add("spring.jpa.hibernate.ddl-auto",()->"validate");
            properties.add("spring.jpa.properties.hibernate.dialect",()->"");
        }
    }
    @BeforeAll void hashOnce() { passwordHash=encoder.encode("T27Test@2026!"); }
    @AfterEach void resetProbe() { reset(inspector); }
    private Account account(String name) throws Exception { return account(name,UserRole.USER); }
    private Account account(String name,UserRole role) throws Exception {
        String email="chat-"+runId+"-"+number.incrementAndGet()+"@fixture.invalid";
        User row=users.saveAndFlush(new User(email,passwordHash,name,role));
        JsonNode login=call(null,post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(new LoginRequest(email,"T27Test@2026!"))),200);
        return new Account(row.getId(),email,login.path("token").asText());
    }
    private MvcResult perform(Account viewer,MockHttpServletRequestBuilder request,int status) throws Exception {
        if (viewer!=null) request.header("Authorization","Bearer "+viewer.token());
        MvcResult result=mvc.perform(request).andReturn();
        assertEquals(status,result.getResponse().getStatus(),()->"Unexpected Chat HTTP status; exception location only: "
                +(result.getResolvedException()==null?"none":result.getResolvedException().getClass().getSimpleName()+" "+Arrays.stream(result.getResolvedException().getStackTrace()).limit(4).toList()));
        return result;
    }
    private JsonNode call(Account viewer,MockHttpServletRequestBuilder request,int status) throws Exception {
        var response=perform(viewer,request,status).getResponse();
        return response.getContentAsByteArray().length==0?json.nullNode():json.readTree(response.getContentAsByteArray());
    }
    private MockHttpServletRequestBuilder request(String method,String path,Object body) throws Exception {
        return switch(method) {
            case "POST" -> post(path).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body));
            case "PATCH" -> patch(path).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body));
            default -> throw new IllegalArgumentException();
        };
    }
    private void friends(Account a,Account b) throws Exception {
        var invitation=call(a,request("POST","/api/v1/friends/requests",Map.of("receiverId",b.id())),201);
        call(b,request("POST","/api/v1/friends/requests/"+invitation.path("requestId").asLong()+"/accept",Map.of("version",invitation.path("version").asLong())),200);
    }
    private long start(Account a,Account b) throws Exception { return call(a,request("POST","/api/v1/conversations",Map.of("recipientId",b.id())),201).path("id").asLong(); }
    private String path(long id) { return "/api/v1/conversations/"+id; }
    private Map<String,Object> text(String key,String body) { return Map.of("clientMessageId",key,"type","TEXT","body",body); }
    private JsonNode send(Account a,long id,String body) throws Exception { return call(a,request("POST",path(id)+"/messages",text(UUID.randomUUID().toString(),body)),201); }
    private JsonNode detail(Account a,long id) throws Exception { return call(a,get(path(id)),200); }
    private JsonNode ack(Account a,long id,long messageId) throws Exception { return call(a,request("PATCH",path(id)+"/read",Map.of("lastReadMessageId",messageId)),200); }
    private long count(long id) { return jdbc.queryForObject("select count(*) from chat_messages where conversation_id=?",Long.class,id); }
    private byte[] png() throws Exception {
        var bytes=new ByteArrayOutputStream(); ImageIO.write(new BufferedImage(3,2,BufferedImage.TYPE_INT_RGB),"png",bytes); return bytes.toByteArray();
    }
    private String sha(byte[] bytes) throws Exception { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes)); }
    private long init(Account a,long id,String type,String mime,long bytes,int status) throws Exception {
        return call(a,request("POST",path(id)+"/attachments",Map.of("clientUploadId",UUID.randomUUID().toString(),"type",type,"mimeType",mime,"sizeBytes",bytes)),status).path("id").asLong();
    }
    private String content(long id,long upload) { return path(id)+"/attachments/"+upload+"/content"; }
    private MockHttpServletRequestBuilder upload(long id,long file,byte[] bytes,String mime) throws Exception {
        return put(content(id,file)).contentType(mime).header("Content-Length",bytes.length).header("X-Content-SHA256",sha(bytes)).content(bytes);
    }

    @Test void bidirectionalStartPersistsExactlyOnePairAndTwoMembers() throws Exception {
        var a=account("Start A");var b=account("Start B");friends(a,b);long id=start(a,b);
        assertEquals(id,call(b,request("POST","/api/v1/conversations",Map.of("recipientId",a.id())),200).path("id").asLong());
        assertEquals(2,jdbc.queryForObject("select count(*) from chat_participants where conversation_id=?",Integer.class,id));
        assertTrue(detail(a,id).path("canSend").asBoolean());assertTrue(detail(b,id).path("lastMessage").isNull());
        assertEquals(id,call(b,get("/api/v1/conversations"),200).path("content").get(0).path("id").asLong());
    }
    @Test void concurrentOppositeStartsAndIdempotentSendsHaveSingleCommit() throws Exception {
        var a=account("Concurrent A");var b=account("Concurrent B");friends(a,b);
        ExecutorService pool=Executors.newFixedThreadPool(6);
        try {
            CountDownLatch start=new CountDownLatch(1); List<Future<MvcResult>> results=new ArrayList<>();
            for(int i=0;i<6;i++){var actor=i%2==0?a:b;var peer=i%2==0?b:a;
                results.add(pool.submit(()->{start.await();return mvc.perform(request("POST","/api/v1/conversations",Map.of("recipientId",peer.id())).header("Authorization","Bearer "+actor.token())).andReturn();}));}
            start.countDown(); Set<Long> ids=new HashSet<>();int created=0;
            for(var future:results){var result=future.get(20,TimeUnit.SECONDS);int status=result.getResponse().getStatus();assertTrue(status==200||status==201);if(status==201)created++;ids.add(json.readTree(result.getResponse().getContentAsByteArray()).path("id").asLong());}
            assertEquals(1,created);assertEquals(1,ids.size());long id=ids.iterator().next();
            String key=UUID.randomUUID().toString();CountDownLatch send=new CountDownLatch(1);results.clear();
            for(int i=0;i<6;i++)results.add(pool.submit(()->{send.await();return mvc.perform(request("POST",path(id)+"/messages",text(key,"Một lần 👋")).header("Authorization","Bearer "+a.token())).andReturn();}));
            send.countDown();created=0;Set<Long> messages=new HashSet<>();
            for(var future:results){var result=future.get(20,TimeUnit.SECONDS);int status=result.getResponse().getStatus();assertTrue(status==200||status==201);if(status==201)created++;messages.add(json.readTree(result.getResponse().getContentAsByteArray()).path("id").asLong());}
            assertEquals(1,created);assertEquals(1,messages.size());assertEquals(1,count(id));assertEquals(1,detail(b,id).path("unreadCount").asInt());
        }finally{pool.shutdownNow();}
    }
    @Test void emojiVietnameseAndWhitespaceRoundTripExactlyThroughJsonAndDatabase() throws Exception {
        var a=account("Unicode A");var b=account("Unicode B");friends(a,b);long id=start(a,b);
        String body="  Xin chào 👩🏽‍💻 👨‍👩‍👧‍👦 🇻🇳 ❤️ e\u0301 é\n\t  ";
        var sent=send(a,id,body);assertEquals(body,sent.path("body").asText());assertEquals(a.id(),sent.path("senderId").asLong());
        var history=call(b,get(path(id)+"/messages"),200).path("content").get(0);
        assertEquals(body,history.path("body").asText());assertEquals(sent.path("id"),history.path("id"));
        assertEquals(body,jdbc.queryForObject("select body from chat_messages where id=?",String.class,sent.path("id").asLong()));
        assertTrue(Instant.parse(history.path("createdAt").asText()).isBefore(Instant.now().plusSeconds(1)));
        assertEquals(0,detail(a,id).path("unreadCount").asInt());assertEquals(1,detail(b,id).path("unreadCount").asInt());
    }
    @Test void readPointerIsMonotonicOwnSendDoesNotReadIncomingAndReplayDoesNotBumpActivity() throws Exception {
        var a=account("Read A");var b=account("Read B");friends(a,b);long id=start(a,b);
        String key=UUID.randomUUID().toString();var first=call(a,request("POST",path(id)+"/messages",text(key,"First")),201);
        var reply=send(b,id,"Reply");assertEquals(1,detail(a,id).path("unreadCount").asInt());assertEquals(1,detail(b,id).path("unreadCount").asInt());
        var current=ack(a,id,reply.path("id").asLong());var stale=ack(a,id,first.path("id").asLong());
        assertEquals(current.path("lastReadSequence"),stale.path("lastReadSequence"));assertEquals(current.path("lastReadAt"),stale.path("lastReadAt"));
        assertEquals(0,detail(a,id).path("unreadCount").asInt());ack(b,id,first.path("id").asLong());
        var before=detail(a,id).path("lastActivityAt");call(a,request("POST",path(id)+"/messages",text(key,"First")),200);
        assertEquals(before,detail(a,id).path("lastActivityAt"));assertEquals(2,count(id));
        call(a,request("POST",path(id)+"/messages",text(key,"Different")),409);
        send(a,id,"After ack");assertEquals(1,detail(b,id).path("unreadCount").asInt());
        assertTrue(call(a,get(path(id)+"/messages"),200).path("content").get(2).path("readByRecipient").asBoolean());
    }
    @Test void outsiderAndAdminCannotReadWriteAckOrSpoofSender() throws Exception {
        var a=account("Private A");var b=account("Private B");var c=account("Private C");var admin=account("Private Admin",UserRole.ADMIN);friends(a,b);long id=start(a,b);var message=send(a,id,"Private fixture");
        for(var outsider:List.of(c,admin)) {
            call(outsider,get(path(id)),404);call(outsider,get(path(id)+"/messages"),404);
            call(outsider,request("POST",path(id)+"/messages",text(UUID.randomUUID().toString(),"Denied")),404);
            call(outsider,request("PATCH",path(id)+"/read",Map.of("lastReadMessageId",message.path("id").asLong())),404);
            assertEquals(0,call(outsider,get("/api/v1/conversations"),200).path("totalElements").asInt());
        }
        Map<String,Object> spoof=new HashMap<>(text(UUID.randomUUID().toString(),"Spoof"));spoof.put("senderId",b.id());
        call(a,request("POST",path(id)+"/messages",spoof),400);assertEquals(1,count(id));
        call(null,get(path(id)),401);call(null,get("/api/v1/conversations"),401);
        perform(null,get(path(id)).header("Authorization","Bearer invalid.test.token"),401);
    }
    @Test void acceptedActiveUnblockedPolicyPreservesHistoryButRestrictsProfilesAndNewWrites() throws Exception {
        var a=account("Policy A");var b=account("Policy B");
        call(a,request("POST","/api/v1/conversations",Map.of("recipientId",b.id())),403);
        friends(a,b);long id=start(a,b);String key=UUID.randomUUID().toString();var message=call(a,request("POST",path(id)+"/messages",text(key,"Before block")),201);
        call(b,post("/api/v1/users/"+a.id()+"/block"),200);
        assertFalse(detail(a,id).path("canSend").asBoolean());assertFalse(detail(a,id).path("peer").path("available").asBoolean());
        assertTrue(detail(a,id).path("peer").path("displayName").isNull());
        call(a,request("POST",path(id)+"/messages",text(UUID.randomUUID().toString(),"New denied")),403);
        call(a,request("POST",path(id)+"/messages",text(key,"Before block")),200);
        call(b,get(path(id)+"/messages"),200);ack(b,id,message.path("id").asLong());
        assertEquals(id,call(a,request("POST","/api/v1/conversations",Map.of("recipientId",b.id())),200).path("id").asLong());
        jdbc.update("update users set status='SUSPENDED' where id=?",b.id());
        call(b,get(path(id)),401);call(a,get(path(id)+"/messages"),200);
    }
    @Test void invalidInputsForeignReadTargetsAndPagingBoundariesAreRejected() throws Exception {
        var a=account("Input A");var b=account("Input B");var c=account("Input C");friends(a,b);friends(a,c);long id=start(a,b),other=start(a,c);
        long foreign=send(a,other,"Other conversation").path("id").asLong();
        call(a,request("PATCH",path(id)+"/read",Map.of("lastReadMessageId",foreign)),400);
        call(a,request("POST","/api/v1/conversations",Map.of("recipientId",a.id())),400);
        call(a,request("POST","/api/v1/conversations",Map.of("recipientId",Long.MAX_VALUE)),404);
        for(String body:List.of(""," \n\t\u00a0\u200d","x".repeat(2001),"bad\u0000input","\uD83D"))call(a,request("POST",path(id)+"/messages",text(UUID.randomUUID().toString(),body)),400);
        call(a,request("POST",path(id)+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type","SHARED_POST","sharedPostId",1,"body","invalid snapshot")),400);
        call(a,get(path(id)+"/messages").param("limit","0"),400);call(a,get(path(id)+"/messages").param("beforeSequence","0"),400);
        call(a,get("/api/v1/conversations").param("size","51"),400);call(a,get("/api/v1/conversations").param("page","10001"),400);
        call(a,get(path(Long.MAX_VALUE)),404);assertEquals(0,count(id));
    }
    @Test void stableCursorAndInboxPaginationUseStoredMessages() throws Exception {
        var a=account("Paging A");var b=account("Paging B");var c=account("Paging C");friends(a,b);friends(a,c);long id=start(a,b),other=start(a,c);
        for(int i=0;i<5;i++)send(a,id,"Message "+i);
        Set<Long> ids=new HashSet<>();Long cursor=null;int pages=0;
        do {var request=get(path(id)+"/messages").param("limit","2");if(cursor!=null)request.param("beforeSequence",cursor.toString());
            var page=call(b,request,200);long previous=Long.MAX_VALUE;
            for(var row:page.path("content")){assertTrue(row.path("sequence").asLong()<previous);previous=row.path("sequence").asLong();assertTrue(ids.add(row.path("id").asLong()));}
            cursor=page.path("nextBeforeSequence").isNull()?null:page.path("nextBeforeSequence").asLong();pages++;
        }while(cursor!=null && pages<10);
        assertEquals(5,ids.size());assertEquals(3,pages);
        assertEquals(id,call(a,get("/api/v1/conversations").param("size","1"),200).path("content").get(0).path("id").asLong());
        assertEquals(other,call(a,get("/api/v1/conversations").param("size","1").param("page","1"),200).path("content").get(0).path("id").asLong());
    }
    @Test void privateImageIsOwnerOnlyUntilAttachedThenBothParticipantsCanUseRangeAndHead() throws Exception {
        var a=account("Image A");var b=account("Image B");var c=account("Image C");var admin=account("Image Admin",UserRole.ADMIN);friends(a,b);long id=start(a,b);byte[] bytes=png();long file=init(a,id,"IMAGE","image/png",bytes.length,201);
        call(a,get(path(id)+"/attachments/"+file),200);call(b,get(path(id)+"/attachments/"+file),404);
        var ready=call(a,upload(id,file,bytes,"image/png"),200);assertEquals("READY",ready.path("status").asText());
        String serialized=ready.toString();assertFalse(serialized.contains("storageKey"));assertFalse(serialized.contains("sha256"));assertFalse(serialized.contains("uploads/"));
        assertArrayEquals(bytes,perform(a,get(content(id,file)),200).getResponse().getContentAsByteArray());
        call(b,get(content(id,file)),404);call(b,upload(id,file,bytes,"image/png"),404);
        call(a,upload(id,file,bytes,"image/png"),200);
        var body=Map.of("clientMessageId",UUID.randomUUID().toString(),"type","IMAGE","attachmentId",file,"body","Ảnh 👋");
        var sent=call(a,request("POST",path(id)+"/messages",body),201);assertEquals(file,sent.path("attachment").path("id").asLong());
        for(var peer:List.of(a,b)) {
            assertArrayEquals(bytes,perform(peer,get(content(id,file)),200).getResponse().getContentAsByteArray());
            var range=perform(peer,get(content(id,file)).header("Range","bytes=0-7"),206).getResponse();
            assertArrayEquals(Arrays.copyOf(bytes,8),range.getContentAsByteArray());assertEquals("bytes 0-7/"+bytes.length,range.getHeader("Content-Range"));assertEquals("8",range.getHeader("Content-Length"));
            assertEquals("nosniff",range.getHeader("X-Content-Type-Options"));assertTrue(range.getHeader("Cache-Control").contains("no-store"));
            assertEquals(Integer.toString(bytes.length),perform(peer,head(content(id,file)),200).getResponse().getHeader("Content-Length"));
        }
        perform(b,get(content(id,file)).header("Range","bytes=999999-"),416);
        assertArrayEquals(bytes,perform(b,get(content(id,file)).header("Range","bytes=0-1").header("If-Range","\"unknown-validator\""),200).getResponse().getContentAsByteArray());
        for(var outsider:List.of(c,admin)) {call(outsider,get(content(id,file)).header("Range","bytes=0-1"),404);call(outsider,get(path(id)+"/attachments/"+file),404);}
        call(null,get(content(id,file)),401);
        call(a,request("POST",path(id)+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type","IMAGE","attachmentId",file)),409);
        call(b,post("/api/v1/users/"+a.id()+"/block"),200);assertArrayEquals(bytes,perform(b,get(content(id,file)),200).getResponse().getContentAsByteArray());
        assertEquals("ATTACHED",jdbc.queryForObject("select upload_status from chat_attachments where id=?",String.class,file));
        String key=jdbc.queryForObject("select storage_key from chat_attachments where id=?",String.class,file);
        // T31.9 routes public-upload reads through authorization; Chat bytes remain inaccessible there.
        var publicAttempt=mvc.perform(get("/uploads/"+key)).andReturn();
        assertInstanceOf(vn.cirvia.common.exception.ResourceNotFoundException.class,publicAttempt.getResolvedException());
        assertEquals(404,publicAttempt.getResponse().getStatus());
        assertFalse(Set.of(200,206).contains(publicAttempt.getResponse().getStatus()));
    }
    @Test void uploadMetadataChecksumFormatAndCrossConversationOwnershipAreEnforced() throws Exception {
        var a=account("Upload A");var b=account("Upload B");var c=account("Upload C");friends(a,b);friends(a,c);long id=start(a,b),other=start(a,c);byte[] bytes=png();
        init(a,id,"VIDEO","video/mp4",50L*1024*1024+1,413);init(a,id,"IMAGE","image/gif",10,415);
        long file=init(a,id,"IMAGE","image/png",bytes.length,201);
        call(a,put(content(id,file)).contentType("image/png").header("X-Content-SHA256",sha(bytes)),411);
        call(a,put(content(id,file)).contentType("image/png").header("Content-Length",bytes.length).header("X-Content-SHA256","0".repeat(64)).content(bytes),400);
        assertEquals("FAILED",jdbc.queryForObject("select upload_status from chat_attachments where id=?",String.class,file));
        call(a,upload(id,file,bytes,"image/jpeg"),400);call(a,upload(id,file,bytes,"image/png"),200);
        call(a,request("POST",path(other)+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type","IMAGE","attachmentId",file)),404);
        call(b,request("POST",path(id)+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type","IMAGE","attachmentId",file)),404);
        byte[] invalid="this is not a PNG image".getBytes(java.nio.charset.StandardCharsets.UTF_8);long broken=init(a,id,"IMAGE","image/png",invalid.length,201);
        call(a,upload(id,broken,invalid,"image/png"),415);assertEquals("FAILED",jdbc.queryForObject("select upload_status from chat_attachments where id=?",String.class,broken));assertEquals(0,count(id));
    }
    @Test void probeTimeoutFailsSafelyAndRetryUsesANewGeneration() throws Exception {
        var a=account("Timeout A");var b=account("Timeout B");friends(a,b);long id=start(a,b);byte[] bytes=png();long file=init(a,id,"IMAGE","image/png",bytes.length,201);
        doThrow(ChatFailure.unavailable()).when(inspector).inspect(any(Path.class),eq("IMAGE"),eq("image/png"));
        var error=call(a,upload(id,file,bytes,"image/png"),503);assertEquals("CHAT_MEDIA_UNAVAILABLE",error.path("code").asText());
        assertEquals("FAILED",jdbc.queryForObject("select upload_status from chat_attachments where id=?",String.class,file));assertEquals(0,count(id));
        String previous=jdbc.queryForObject("select storage_key from chat_attachments where id=?",String.class,file);
        assertFalse(Files.exists(Path.of(System.getProperty("java.io.tmpdir"),"t27-private-media",previous)));
        reset(inspector);call(a,upload(id,file,bytes,"image/png"),200);
        assertNotEquals(previous,jdbc.queryForObject("select storage_key from chat_attachments where id=?",String.class,file));
    }
    @Test void blockDuringInspectionPreventsReadyAndCleansOnlyOwnGeneration() throws Exception {
        var a=account("Race A");var b=account("Race B");friends(a,b);long id=start(a,b);byte[] bytes=png();long file=init(a,id,"IMAGE","image/png",bytes.length,201);
        CountDownLatch inspecting=new CountDownLatch(1),release=new CountDownLatch(1);
        doAnswer(invocation->{inspecting.countDown();if(!release.await(10,TimeUnit.SECONDS))throw ChatFailure.unavailable();return invocation.callRealMethod();}).when(inspector).inspect(any(Path.class),eq("IMAGE"),eq("image/png"));
        var pool=Executors.newSingleThreadExecutor();
        try {
            Future<JsonNode> future=pool.submit(()->call(a,upload(id,file,bytes,"image/png"),403));
            assertTrue(inspecting.await(10,TimeUnit.SECONDS));call(b,post("/api/v1/users/"+a.id()+"/block"),200);release.countDown();future.get(15,TimeUnit.SECONDS);
            assertEquals("FAILED",jdbc.queryForObject("select upload_status from chat_attachments where id=?",String.class,file));assertEquals(0,count(id));
        }finally{release.countDown();pool.shutdownNow();}
    }
    @Test void expiredUnattachedCleanupPreservesSentMedia() throws Exception {
        var a=account("Cleanup A");var b=account("Cleanup B");friends(a,b);long id=start(a,b);byte[] bytes=png();
        long expired=init(a,id,"IMAGE","image/png",bytes.length,201),sent=init(a,id,"IMAGE","image/png",bytes.length,201);
        call(a,upload(id,expired,bytes,"image/png"),200);call(a,upload(id,sent,bytes,"image/png"),200);
        call(a,request("POST",path(id)+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type","IMAGE","attachmentId",sent)),201);
        jdbc.update("update chat_attachments set expires_at=? where id=?",java.sql.Timestamp.from(Instant.now().minusSeconds(5)),expired);
        media.cleanup();assertEquals("EXPIRED",jdbc.queryForObject("select upload_status from chat_attachments where id=?",String.class,expired));
        assertNull(jdbc.queryForObject("select storage_key from chat_attachments where id=?",String.class,expired));
        assertArrayEquals(bytes,perform(b,get(content(id,sent)),200).getResponse().getContentAsByteArray());
    }
    @Test void corsPreflightAllowsPrivateRangeHeadersOnlyForApprovedOrigins() throws Exception {
        var allowed=perform(null,options("/api/v1/conversations/1/attachments/1/content").header("Origin","http://localhost:5173")
                .header("Access-Control-Request-Method","PUT").header("Access-Control-Request-Headers","authorization,content-type,x-content-sha256"),200).getResponse();
        assertEquals("http://localhost:5173",allowed.getHeader("Access-Control-Allow-Origin"));
        perform(null,options("/api/v1/conversations/1/attachments/1/content").header("Origin","https://untrusted.invalid").header("Access-Control-Request-Method","GET"),403);
    }
    @Test void actualMp4ProbeDecodeUploadAndProtectedPlayback() throws Exception {
        String fixture=System.getenv("T27_VIDEO_FIXTURE");assumeTrue(fixture!=null && Files.isRegularFile(Path.of(fixture)),"Optional actual FFmpeg fixture not configured");
        var a=account("Video A");var b=account("Video B");friends(a,b);long id=start(a,b);byte[] bytes=Files.readAllBytes(Path.of(fixture));
        long file=init(a,id,"VIDEO","video/mp4",bytes.length,201);var ready=call(a,upload(id,file,bytes,"video/mp4"),200);
        assertEquals("video/mp4",ready.path("attachment").path("mimeType").asText());assertTrue(ready.path("attachment").path("durationMs").asLong()>0);
        call(a,request("POST",path(id)+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type","VIDEO","attachmentId",file)),201);
        var range=perform(b,get(content(id,file)).header("Range","bytes=0-15"),206).getResponse();assertEquals(16,range.getContentAsByteArray().length);
        assertEquals("h264",jdbc.queryForObject("select video_codec from chat_attachments where id=?",String.class,file));
    }
    @Test void uploadReservationReplayQuotaAndConcurrentPutAreSafe() throws Exception {
        var a=account("Lease A");var b=account("Lease B");friends(a,b);long id=start(a,b);byte[] bytes=png();
        String key=UUID.randomUUID().toString();var initBody=Map.of("clientUploadId",key,"type","IMAGE","mimeType","image/png","sizeBytes",bytes.length);
        long file=call(a,request("POST",path(id)+"/attachments",initBody),201).path("id").asLong();
        assertEquals(file,call(a,request("POST",path(id)+"/attachments",initBody),200).path("id").asLong());
        CountDownLatch inspecting=new CountDownLatch(1),release=new CountDownLatch(1);
        doAnswer(invocation->{inspecting.countDown();if(!release.await(10,TimeUnit.SECONDS))throw ChatFailure.unavailable();return invocation.callRealMethod();}).when(inspector).inspect(any(Path.class),eq("IMAGE"),eq("image/png"));
        var pool=Executors.newSingleThreadExecutor();
        try {
            var first=pool.submit(()->call(a,upload(id,file,bytes,"image/png"),200));assertTrue(inspecting.await(10,TimeUnit.SECONDS));
            call(a,upload(id,file,bytes,"image/png"),409);release.countDown();assertEquals("READY",first.get(15,TimeUnit.SECONDS).path("status").asText());
        }finally{release.countDown();pool.shutdownNow();}
        for(int i=0;i<9;i++)init(a,id,"IMAGE","image/png",bytes.length,201);
        init(a,id,"IMAGE","image/png",bytes.length,409);
        assertEquals(10,jdbc.queryForObject("select count(*) from chat_attachments where uploader_id=?",Integer.class,a.id()));
    }
    @Test void logoutRevokesChatAndPeerSuspensionStopsSendingWithoutDeletingHistory() throws Exception {
        var a=account("Session A");var b=account("Session B");friends(a,b);long id=start(a,b);send(a,id,"Retained");
        jdbc.update("update users set status='SUSPENDED' where id=?",b.id());
        call(a,get(path(id)+"/messages"),200);assertFalse(detail(a,id).path("canSend").asBoolean());assertTrue(detail(a,id).path("peer").path("avatarId").isNull());
        call(a,request("POST",path(id)+"/messages",text(UUID.randomUUID().toString(),"Denied")),403);call(b,get(path(id)),401);
        perform(a,post("/api/v1/auth/logout"),204);call(a,get(path(id)),401);assertEquals(1,count(id));
    }
    @Test void runtimeOpenApiPublishesAllChatOperationsAndTypedDtos() throws Exception {
        var api=call(null,get("/v3/api-docs"),200).path("paths");
        for(String route:List.of("/api/v1/conversations","/api/v1/conversations/{id}","/api/v1/conversations/{id}/messages",
                "/api/v1/conversations/{id}/read","/api/v1/conversations/{id}/attachments",
                "/api/v1/conversations/{id}/attachments/{attachmentId}","/api/v1/conversations/{id}/attachments/{attachmentId}/content")) assertTrue(api.has(route));
        assertTrue(api.path("/api/v1/conversations/{id}/messages").path("post").path("requestBody").toString().contains("SendRequest"));
        assertTrue(api.path("/api/v1/conversations/{id}/attachments/{attachmentId}/content").has("head"));
    }
    @Test void failedCommitAcknowledgementNeverDeletesAReadyCommittedFile() throws Exception {
        var a=account("Commit A");var b=account("Commit B");friends(a,b);long id=start(a,b);byte[] bytes=png();
        long file=init(a,id,"IMAGE","image/png",bytes.length,201);var commits=new AtomicInteger();
        var lostAcknowledgement=new org.springframework.transaction.PlatformTransactionManager() {
            @Override public org.springframework.transaction.TransactionStatus getTransaction(org.springframework.transaction.TransactionDefinition definition) { return transactions.getTransaction(definition); }
            @Override public void commit(org.springframework.transaction.TransactionStatus status) {
                transactions.commit(status);
                if(commits.incrementAndGet()==2)throw new org.springframework.transaction.TransactionSystemException("Test-only lost commit acknowledgement");
            }
            @Override public void rollback(org.springframework.transaction.TransactionStatus status) { transactions.rollback(status); }
        };
        var service=new ChatMediaService(authorization,attachments,messageRows,privateStorage,inspector,lostAcknowledgement,true);
        assertThrows(org.springframework.transaction.TransactionSystemException.class,
                ()->service.upload(a.id(),id,file,"image/png",(long)bytes.length,sha(bytes),new ByteArrayInputStream(bytes)));
        assertEquals("READY",call(a,get(path(id)+"/attachments/"+file),200).path("status").asText());
        assertArrayEquals(bytes,perform(a,get(content(id,file)),200).getResponse().getContentAsByteArray());
        call(a,request("POST",path(id)+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type","IMAGE","attachmentId",file)),201);
        assertArrayEquals(bytes,perform(b,get(content(id,file)),200).getResponse().getContentAsByteArray());
    }

    private long postBy(Account author, String text) throws Exception {
        return call(author,request("POST","/api/v1/posts",Map.of("text",text)),201).path("id").asLong();
    }
    private Map<String,Object> shared(String key, long postId) {
        return Map.of("clientMessageId",key,"type","SHARED_POST","sharedPostId",postId);
    }
    private JsonNode preview(Account actor,long conversation,long message) throws Exception {
        return call(actor,get(path(conversation)+"/shared-posts?messageIds="+message),200).get(0);
    }
    @Test void sharedPostPersistsReferenceReusesPairAndRetriesExactlyOnce() throws Exception {
        var a=account("Share A");var b=account("Share B");friends(a,b);long id=start(a,b);
        long postId=postBy(a,"Bài chia sẻ 👩🏽‍💻");String key=UUID.randomUUID().toString();
        var sent=call(a,request("POST",path(id)+"/messages",shared(key,postId)),201);
        assertEquals(id,call(b,request("POST","/api/v1/conversations",Map.of("recipientId",a.id())),200).path("id").asLong());
        assertEquals(sent.path("id"),call(a,request("POST",path(id)+"/messages",shared(key,postId)),200).path("id"));
        long message=sent.path("id").asLong();assertEquals(1,count(id));assertTrue(sent.path("body").isNull());assertTrue(sent.path("attachment").isNull());
        assertEquals(postId,jdbc.queryForObject("select shared_post_id from chat_messages where id=?",Long.class,message));
        assertNull(jdbc.queryForObject("select body from chat_messages where id=?",String.class,message));
        assertEquals(1,detail(b,id).path("unreadCount").asInt());
        assertEquals(postId,call(b,get(path(id)+"/messages"),200).path("content").get(0).path("sharedPostId").asLong());
        assertEquals("Bài chia sẻ 👩🏽‍💻",preview(b,id,message).path("textExcerpt").asText());
        assertEquals("Share A",preview(a,id,message).path("authorDisplayName").asText());
        long other=postBy(a,"Other");call(a,request("POST",path(id)+"/messages",shared(key,other)),409);
        ack(b,id,message);assertEquals(0,detail(b,id).path("unreadCount").asInt());
    }
    @Test void sharedPostCurrentPermissionsRedactEveryPreviewAfterHideDeleteOrBlock() throws Exception {
        var a=account("Visibility A");var b=account("Visibility B");var author=account("Visibility author");friends(a,b);long id=start(a,b);
        long post=postBy(author,"restricted-excerpt");
        jdbc.update("update posts set image_url='/uploads/restricted-photo.jpg' where id=?",post);
        long message=call(a,request("POST",path(id)+"/messages",shared(UUID.randomUUID().toString(),post)),201).path("id").asLong();
        assertTrue(preview(b,id,message).path("available").asBoolean());
        for(String visibility:List.of("HIDDEN","DELETED")) {
            jdbc.update("update posts set visibility=? where id=?",visibility,post);
            for(var actor:List.of(a,b)) {
                var unavailable=preview(actor,id,message);assertFalse(unavailable.path("available").asBoolean());
                assertTrue(unavailable.path("textExcerpt").isNull());assertTrue(unavailable.path("thumbnailUrl").isNull());assertTrue(unavailable.path("authorDisplayName").isNull());
                call(actor,get("/api/v1/posts/"+post),404);
                call(actor,request("POST",path(id)+"/messages",shared(UUID.randomUUID().toString(),post)),404);
            }
            assertEquals(message,call(a,request("POST",path(id)+"/messages",shared(jdbc.queryForObject("select client_message_id from chat_messages where id=?",String.class,message),post)),200).path("id").asLong());
        }
        jdbc.update("update posts set visibility='PUBLISHED' where id=?",post);
        call(b,post("/api/v1/users/"+author.id()+"/block"),200);
        assertFalse(preview(b,id,message).path("available").asBoolean());assertTrue(preview(a,id,message).path("available").asBoolean());
        call(a,request("POST",path(id)+"/messages",shared(UUID.randomUUID().toString(),post)),404);
        call(b,get("/api/v1/posts/"+post),404);
        jdbc.update("update posts set deleted_at=CURRENT_TIMESTAMP where id=?",post);
        assertFalse(preview(a,id,message).path("available").asBoolean());assertEquals(1,count(id));
    }
    @Test void sharedPostMembershipBoundsAndMessagingEligibilityAreEnforced() throws Exception {
        var a=account("Eligibility A");var b=account("Eligibility B");var c=account("Eligibility C");friends(a,b);long id=start(a,b),post=postBy(a,"safe");
        long message=call(a,request("POST",path(id)+"/messages",shared(UUID.randomUUID().toString(),post)),201).path("id").asLong();
        call(c,get(path(id)+"/shared-posts?messageIds="+message),404);
        call(c,request("POST",path(id)+"/messages",shared(UUID.randomUUID().toString(),post)),404);
        call(b,get(path(id)+"/shared-posts?messageIds=999999999"),404);
        call(b,get(path(id)+"/shared-posts?messageIds=0"),400);
        call(b,get(path(id)+"/shared-posts?messageIds="+String.join(",",Collections.nCopies(51,"1"))),400);
        var relation=call(a,get("/api/v1/friends/relationship/"+b.id()),200);
        call(a,delete("/api/v1/friends/"+b.id()+"?version="+relation.path("version").asInt()),200);
        call(a,request("POST",path(id)+"/messages",shared(UUID.randomUUID().toString(),post)),403);
        assertTrue(preview(b,id,message).path("available").asBoolean());
        call(b,post("/api/v1/users/"+a.id()+"/block"),200);
        var unavailable=preview(b,id,message);assertFalse(unavailable.path("available").asBoolean());assertTrue(unavailable.path("authorDisplayName").isNull());
        call(a,request("POST",path(id)+"/messages",shared(UUID.randomUUID().toString(),post)),403);
    }
}
