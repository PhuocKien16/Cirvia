package vn.cirvia.likes;

import com.fasterxml.jackson.databind.*;
import java.util.*;
import java.util.concurrent.*;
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
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import vn.cirvia.likes.repository.ReactionRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

@SpringBootTest(properties={"app.bootstrap.seed-demo=false","app.chat.cleanup-enabled=false","app.moderation.enabled=false","logging.level.root=WARN","debug=false"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE) @ActiveProfiles("test") @TestInstance(TestInstance.Lifecycle.PER_CLASS)
class ReactionIntegrationTest {
    @Autowired MockMvc mvc; @Autowired ObjectMapper json; @Autowired JdbcTemplate jdbc;
    @Autowired UserRepository users; @Autowired PasswordEncoder encoder;
    @SpyBean ReactionRepository repository;
    @SpyBean vn.cirvia.moderation.ModerationTrigger moderation;
    String hash;
    record Account(long id,String token) { @Override public String toString(){return "Account[redacted]";} }
    @DynamicPropertySource static void database(DynamicPropertyRegistry p) {
        String url=System.getenv("T31_MYSQL_URL");
        p.add("spring.flyway.enabled",()->false);
        if(url==null||url.isBlank())p.add("spring.datasource.url",()->"jdbc:h2:mem:cirvia_t31;DB_CLOSE_DELAY=-1;MODE=MySQL");
        else {
            if(!url.matches("jdbc:mysql://(?:localhost|127[.]0[.]0[.]1):[0-9]+/cirvia_t31_validation_[a-zA-Z0-9_]+(?:[?].*)?"))throw new IllegalStateException("Only isolated T31 database is allowed");
            p.add("spring.datasource.url",()->url);p.add("spring.datasource.username",()->System.getenv().getOrDefault("T31_MYSQL_USER","root"));
            p.add("spring.datasource.password",()->System.getenv().getOrDefault("T31_MYSQL_PASSWORD",""));p.add("spring.datasource.driver-class-name",()->"com.mysql.cj.jdbc.Driver");
            p.add("spring.jpa.hibernate.ddl-auto",()->"validate");p.add("spring.jpa.properties.hibernate.dialect",()->"");
        }
    }
    @BeforeAll void password(){hash=encoder.encode("ReactionTest@2026!");}
    Account account()throws Exception{return account(UserRole.USER);}
    Account account(UserRole role)throws Exception{
        String email="t31-"+UUID.randomUUID()+"@fixture.invalid";
        var user=users.saveAndFlush(new User(email,hash,"T31 fixture",role));
        var login=call(null,post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("email",email,"password","ReactionTest@2026!"))),200);
        return new Account(user.getId(),login.path("token").asText());
    }
    JsonNode call(Account actor,MockHttpServletRequestBuilder request,int expected)throws Exception{
        if(actor!=null)request.header("Authorization","Bearer "+actor.token());
        var result=mvc.perform(request).andReturn();assertEquals(expected,result.getResponse().getStatus(),"HTTP status mismatch; private response omitted");
        byte[] bytes=result.getResponse().getContentAsByteArray();return bytes.length==0?json.nullNode():json.readTree(bytes);
    }
    long postBy(Account author)throws Exception{return call(author,post("/api/v1/posts").contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"T31 isolated fixture\"}"),201).path("id").asLong();}
    long commentBy(Account author,long post,Long parent,String text)throws Exception{
        var body=new HashMap<String,Object>();body.put("text",text);if(parent!=null)body.put("parentCommentId",parent);
        return call(author,post("/api/v1/posts/"+post+"/comments").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body)),201).path("id").asLong();
    }
    String target(long post,Long comment){return "/api/v1/posts/"+post+(comment==null?"":"/comments/"+comment);}
    JsonNode set(Account actor,long post,Long comment,String type,int status)throws Exception{
        return call(actor,put(target(post,comment)+"/reaction").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("type",type))),status);
    }
    long rows(String table,String column,long id){return jdbc.queryForObject("select count(*) from "+table+" where "+column+"=?",Long.class,id);}

    @Test void sevenTypesSwitchOnOneRowAndRemoveIsIdempotent()throws Exception{
        var a=account();long post=postBy(a);
        for(var type:ReactionType.values()){
            var result=set(a,post,null,type.name(),200);assertEquals(1,result.path("totalCount").asInt());assertEquals(type.name(),result.path("myReaction").asText());
            assertEquals(7,result.path("counts").size());assertEquals(1,result.path("counts").path(type.name()).asInt());
            assertEquals(type==ReactionType.LIKE,result.path("isLiked").asBoolean());assertEquals(1,rows("post_likes","post_id",post));
            assertEquals(result,set(a,post,null,type.name(),200));
        }
        assertEquals(0,call(a,delete(target(post,null)+"/reaction"),200).path("totalCount").asInt());
        assertEquals(0,call(a,delete(target(post,null)+"/reaction"),200).path("totalCount").asInt());assertEquals(0,rows("post_likes","post_id",post));
    }
    @Test void twoUsersAndLegacyLikeFieldsHaveAgreedSemantics()throws Exception{
        var a=account();var b=account();long post=postBy(a);set(a,post,null,"LIKE",200);set(b,post,null,"LOVE",200);
        var result=call(b,get(target(post,null)+"/reactions"),200);assertEquals(2,result.path("totalCount").asInt());assertEquals(1,result.path("likeCount").asInt());assertFalse(result.path("isLiked").asBoolean());
        var detail=call(b,get(target(post,null)),200);assertEquals(result,detail.path("reactionSummary"));assertEquals(1,detail.path("likeCount").asInt());assertFalse(detail.path("isLiked").asBoolean());
        var timestamp=jdbc.queryForObject("select created_at from post_likes where user_id=? and post_id=?",String.class,b.id(),post);
        call(b,delete(target(post,null)+"/like"),200);assertEquals("LOVE",call(b,get(target(post,null)+"/reactions"),200).path("myReaction").asText());
        assertEquals(2,call(b,post(target(post,null)+"/like"),200).path("likeCount").asInt());
        assertEquals(timestamp,jdbc.queryForObject("select created_at from post_likes where user_id=? and post_id=?",String.class,b.id(),post));
        assertEquals(1,call(b,delete(target(post,null)+"/like"),200).path("likeCount").asInt());
        assertEquals(1,call(b,delete(target(post,null)+"/like"),200).path("likeCount").asInt());
    }
    @Test void oldRowsRetainPairTimestampAndDefaultLike()throws Exception{
        var a=account();long post=postBy(a);
        jdbc.update("insert into post_likes(user_id,post_id,created_at,reaction_type) values(?,?,?,'LIKE')",a.id(),post,"2026-11-01 00:00:00.123456");
        var original=jdbc.queryForObject("select created_at from post_likes where user_id=? and post_id=?",String.class,a.id(),post);
        assertEquals(1,call(a,post(target(post,null)+"/like"),200).path("likeCount").asInt());set(a,post,null,"CARE",200);
        assertEquals(original,jdbc.queryForObject("select created_at from post_likes where user_id=? and post_id=?",String.class,a.id(),post));assertEquals(1,rows("post_likes","post_id",post));
    }
    @Test void commentsAndOneLevelRepliesHaveIndependentReactions()throws Exception{
        var a=account();var b=account();long post=postBy(a),root=commentBy(a,post,null,"root"),reply=commentBy(b,post,root,"reply");
        for(var type:ReactionType.values()){set(b,post,root,type.name(),200);assertEquals(1,rows("comment_reactions","comment_id",root));}
        set(a,post,reply,"LOVE",200);var list=call(a,get(target(post,null)+"/comments"),200);
        var child=list.findValues("id").size();assertEquals(2,child);assertEquals(root,list.get(1).path("parentCommentId").asLong());
        assertEquals("LOVE",list.get(1).path("reactionSummary").path("myReaction").asText());
        call(b,delete(target(post,root)+"/reaction"),200);call(b,delete(target(post,root)+"/reaction"),200);assertEquals(0,rows("comment_reactions","comment_id",root));
    }
    @Test void hiddenDeletedAndWrongPostCannotRevealOrMutateReactions()throws Exception{
        var a=account();long post=postBy(a),other=postBy(a),root=commentBy(a,post,null,"root"),reply=commentBy(a,post,root,"reply");set(a,post,reply,"WOW",200);
        set(a,other,reply,"LIKE",404);call(a,get(target(other,reply)+"/reactions"),404);
        jdbc.update("update comments set visibility='HIDDEN' where id=?",root);
        call(a,get(target(post,reply)+"/reactions"),404);set(a,post,reply,"LIKE",404);assertEquals(0,call(a,get(target(post,null)+"/comments"),200).size());
        jdbc.update("update comments set visibility='PUBLISHED' where id=?",root);
        for(String state:List.of("HIDDEN","DELETED")){
            jdbc.update("update posts set visibility=? where id=?",state,post);
            call(a,get(target(post,null)+"/reactions"),404);set(a,post,null,"LIKE",404);call(a,delete(target(post,reply)+"/reaction"),404);
        }
        jdbc.update("update posts set visibility='PUBLISHED',deleted_at=CURRENT_TIMESTAMP where id=?",post);call(a,get(target(post,reply)+"/reactions"),404);
        assertEquals(1,rows("comment_reactions","comment_id",reply));
    }
    @Test void blockedAuthorsAndAdminCannotBypassCurrentAccess()throws Exception{
        var a=account();var b=account();var c=account(UserRole.ADMIN);long post=postBy(a),comment=commentBy(b,post,null,"Private comment");set(a,post,comment,"CARE",200);
        call(b,post("/api/v1/users/"+c.id()+"/block"),200);call(c,get(target(post,comment)+"/reactions"),404);set(c,post,comment,"LOVE",404);
        var retained=call(c,get(target(post,null)+"/comments"),200);
        assertEquals(1,retained.size());assertTrue(retained.get(0).path("reactionSummary").isNull());set(c,post,null,"LIKE",200);
        call(a,post("/api/v1/users/"+c.id()+"/block"),200);call(c,get(target(post,null)+"/reactions"),404);
        var removed=call(c,delete(target(post,null)+"/like"),200);assertEquals(0,removed.path("likeCount").asInt());assertFalse(removed.path("liked").asBoolean());
    }
    @Test void invalidUnauthenticatedAndSpoofedRequestsNeverWrite()throws Exception{
        var a=account();long post=postBy(a);set(null,post,null,"LOVE",403);set(a,post,null,"love",400);set(a,post,null,"DISLIKE",400);
        call(a,put(target(post,null)+"/reaction").contentType(MediaType.APPLICATION_JSON).content("{\"type\":\"LOVE\",\"userId\":999}"),400);
        call(a,put(target(post,null)+"/reaction").contentType(MediaType.APPLICATION_JSON).content("{\"type\":null}"),400);
        assertEquals(0,rows("post_likes","post_id",post));
    }
    @Test void suspendedAuthorsCannotReceiveNewReactionsOrExposeSummary()throws Exception{
        var a=account();var b=account();long post=postBy(a),comment=commentBy(a,post,null,"target");
        jdbc.update("update users set status='SUSPENDED' where id=?",a.id());set(b,post,null,"LIKE",404);call(b,get(target(post,comment)+"/reactions"),404);
    }
    @Test void concurrentDuplicateRequestsKeepOneRowAndStableTotal()throws Exception{
        var a=account();long post=postBy(a);var pool=Executors.newFixedThreadPool(4);var gate=new CountDownLatch(1);
        try {List<Future<JsonNode>> sends=new ArrayList<>();for(int i=0;i<4;i++)sends.add(pool.submit(()->{gate.await();return set(a,post,null,"LOVE",200);}));gate.countDown();
            for(var send:sends)assertEquals(1,send.get(20,TimeUnit.SECONDS).path("totalCount").asInt());
            assertEquals(1,rows("post_likes","post_id",post));
        }finally{pool.shutdownNow();}
    }
    @Test void pageSummariesAreBatchedAndChangesDoNotNotifyOrModerateAgain()throws Exception{
        var a=account();long post=postBy(a);for(int i=0;i<8;i++)commentBy(a,post,null,"comment "+i);
        long notifications=jdbc.queryForObject("select count(*) from friend_notifications",Long.class);
        clearInvocations(moderation);
        set(a,post,null,"LOVE",200);set(a,post,null,"CARE",200);set(a,post,null,"CARE",200);
        clearInvocations(repository);call(a,get("/api/v1/posts"),200);verify(repository,times(1)).summaries(eq(false),anyCollection(),eq(a.id()));
        clearInvocations(repository);var list=call(a,get(target(post,null)+"/comments"),200);assertEquals(8,list.size());verify(repository,times(1)).summaries(eq(true),anyCollection(),eq(a.id()));
        assertEquals(notifications,jdbc.queryForObject("select count(*) from friend_notifications",Long.class));verifyNoInteractions(moderation);
    }
    @Test void unicodeCommentPersistsAndReloadsWithoutChangingModerationFlow()throws Exception{
        var a=account();long post=postBy(a);String text="Tiếng Việt 👩🏽‍💻 👨‍👩‍👧‍👦 🇻🇳 ❤️ e\u0301\nDòng mới";
        long comment=commentBy(a,post,null,text);assertEquals(text,jdbc.queryForObject("select text from comments where id=?",String.class,comment));
        assertEquals(text,call(a,get(target(post,null)+"/comments"),200).get(0).path("text").asText());
    }
    @Test void foreignKeysUniquenessAndEnumAreEnforcedByDatabase()throws Exception{
        var a=account();long post=postBy(a),comment=commentBy(a,post,null,"target");set(a,post,comment,"SAD",200);
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,()->jdbc.update("insert into comment_reactions(user_id,comment_id,reaction_type) values(?,?,'LIKE')",a.id(),comment));
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,()->jdbc.update("insert into comment_reactions(user_id,comment_id,reaction_type) values(?,?,'LIKE')",a.id(),999999999L));
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,()->jdbc.update("update comment_reactions set reaction_type='INVALID' where user_id=? and comment_id=?",a.id(),comment));
    }
}
