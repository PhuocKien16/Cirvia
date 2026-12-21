package vn.cirvia.posts;

import com.fasterxml.jackson.databind.*;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.SpyBean;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import vn.cirvia.auth.dto.*;
import vn.cirvia.posts.repository.SavedPostRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest @AutoConfigureMockMvc @ActiveProfiles("test")
class SavedPostIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @SpyBean SavedPostRepository repository;
    record Account(long id, String token) {}
    Account account() throws Exception {
        String email="saved-"+UUID.randomUUID()+"@cirvia.test";
        vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json,
            new RegisterRequest(email,"SavedTest@2026!","Saved test"));
        var response=call(null,post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
            .content(json.writeValueAsBytes(new LoginRequest(email,"SavedTest@2026!"))),200);
        return new Account(response.path("user").path("id").asLong(),response.path("token").asText());
    }
    JsonNode call(Account viewer, MockHttpServletRequestBuilder request,int expected) throws Exception {
        if(viewer!=null) request.header("Authorization","Bearer "+viewer.token());
        var bytes=mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse().getContentAsByteArray();
        return bytes.length==0?json.nullNode():json.readTree(bytes);
    }
    long postAs(Account author) throws Exception {
        return call(author,post("/api/v1/posts").contentType(MediaType.APPLICATION_JSON)
            .content("{\"text\":\"Saved post test\"}"),201).path("id").asLong();
    }
    String save(long id){return "/api/v1/posts/"+id+"/save";}
    JsonNode list(Account viewer) throws Exception {return call(viewer,get("/api/v1/posts/saved"),200);}
    int count(Account viewer,long id){return jdbc.queryForObject("select count(*) from saved_posts where user_id=? and post_id=?",Integer.class,viewer.id(),id);}

    @Test void pageSummariesKeepViewerLikesAndPublishedCommentCounts() throws Exception {
        var a = account(); var b = account();
        long populated = postAs(a), empty = postAs(a);
        call(a, post("/api/v1/posts/" + populated + "/like"), 200);
        call(b, post("/api/v1/posts/" + populated + "/like"), 200);
        for (String text : List.of("Visible", "Hidden")) {
            var comment = call(b, post("/api/v1/posts/" + populated + "/comments")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(json.writeValueAsBytes(Map.of("text", text))), 201);
            if (text.equals("Hidden")) jdbc.update("update comments set visibility='HIDDEN' where id=?",
                    comment.path("id").asLong());
        }
        for (long id : List.of(populated, empty)) call(b, post(save(id)), 200);
        for (String path : List.of("/api/v1/posts/saved", "/api/v1/users/" + a.id() + "/posts")) {
            var page = call(b, get(path), 200);
            assertEquals(2, page.path("content").size());
            for (var row : page.path("content")) {
                boolean hasInteraction = row.path("id").asLong() == populated;
                assertEquals(hasInteraction ? 2 : 0, row.path("likeCount").asInt());
                assertEquals(hasInteraction ? 1 : 0, row.path("commentCount").asInt());
                assertEquals(hasInteraction, row.path("isLiked").asBoolean());
                assertTrue(row.path("isSaved").asBoolean());
            }
        }
        call(b, delete("/api/v1/posts/" + populated + "/like"), 200);
        var changed = call(b, get("/api/v1/posts/saved"), 200);
        for (var row : changed.path("content")) {
            assertFalse(row.path("isLiked").asBoolean());
            if (row.path("id").asLong() == populated) assertEquals(1, row.path("likeCount").asInt());
        }
    }

    @Test void idempotentPrivateAndPersistentAcrossLoginRequests() throws Exception {
        var a=account();var b=account();long id=postAs(b);
        assertFalse(call(a,get("/api/v1/posts/"+id),200).path("isSaved").asBoolean());
        var saved=call(a,post(save(id)).param("userId",Long.toString(b.id())),200);
        assertTrue(saved.path("isSaved").asBoolean()); assertTrue(saved.path("canSave").asBoolean());
        var before=jdbc.queryForMap("select * from saved_posts where user_id=? and post_id=?",a.id(),id);
        call(a,post(save(id)),200); assertEquals(1,count(a,id)); assertEquals(0,count(b,id));
        assertEquals(before,jdbc.queryForMap("select * from saved_posts where user_id=? and post_id=?",a.id(),id));
        assertTrue(call(a,get("/api/v1/posts/"+id),200).path("isSaved").asBoolean());
        assertFalse(call(b,get("/api/v1/posts/"+id),200).path("isSaved").asBoolean());
        assertEquals(0,list(b).path("totalElements").asInt());
        var page=list(a); assertEquals(1,page.path("totalElements").asInt());
        var row=page.path("content").get(0); assertEquals(id,row.path("id").asLong());
        assertFalse(row.has("authorEmail"));assertFalse(row.has("userId"));assertFalse(row.has("saveCount"));
        call(a,delete(save(id)),200);call(a,delete(save(id)),200);
        assertEquals(0,count(a,id)); assertEquals(0,list(a).path("totalElements").asInt());
    }
    @Test void paginationFiltersRevokedContentBeforeCountingAndUsesStableTieBreak() throws Exception {
        var a=account();var b=account();var c=account();var d=account();
        long p1=postAs(b),p2=postAs(b),hidden=postAs(b),deleted=postAs(b),blocked=postAs(c),inactive=postAs(d);
        for(long id:List.of(p1,p2,hidden,deleted,blocked,inactive)) call(a,post(save(id)),200);
        jdbc.update("update saved_posts set created_at='2026-01-01 00:00:00' where user_id=?",a.id());
        jdbc.update("update posts set visibility='HIDDEN' where id=?",hidden);
        call(b,delete("/api/v1/posts/"+deleted),204);
        call(c,post("/api/v1/users/"+a.id()+"/block"),200);
        jdbc.update("update users set status='SUSPENDED' where id=?",d.id());
        var first=call(a,get("/api/v1/posts/saved").param("size","1"),200);
        assertEquals(2,first.path("totalElements").asInt());assertEquals(2,first.path("totalPages").asInt());
        assertEquals(p2,first.path("content").get(0).path("id").asLong());
        assertEquals(p1,call(a,get("/api/v1/posts/saved").param("size","1").param("page","1"),200).path("content").get(0).path("id").asLong());
        assertEquals(0,call(a,get("/api/v1/posts/saved").param("size","1").param("page","2"),200).path("content").size());
        for(long id:List.of(hidden,deleted,inactive)) {call(a,post(save(id)),404);call(a,delete(save(id)),404);}
        assertEquals(6,jdbc.queryForObject("select count(*) from saved_posts where user_id=?",Integer.class,a.id()));
    }
    @Test void blockBothDirectionsDeniesFeedDetailBookmarkAndFriendship() throws Exception {
        var a=account();var b=account();long pa=postAs(a),pb=postAs(b);
        call(a,post(save(pb)),200);call(b,post(save(pa)),200);
        call(a,post("/api/v1/users/"+b.id()+"/block"),200);
        for(var pair:List.of(Map.entry(a,pb),Map.entry(b,pa))) {
            call(pair.getKey(),post(save(pair.getValue())),403);call(pair.getKey(),delete(save(pair.getValue())),403);
            call(pair.getKey(),get("/api/v1/posts/"+pair.getValue()),404);
            assertEquals(0,list(pair.getKey()).path("totalElements").asInt());
            var feed=call(pair.getKey(),get("/api/v1/posts").param("size","50"),200).path("content");
            for(var row:feed) assertNotEquals(pair.getValue().longValue(),row.path("id").asLong());
        }
        call(b,post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON).content("{\"receiverId\":"+a.id()+"}"),403);
        call(a,delete("/api/v1/users/"+b.id()+"/block"),204);
        assertEquals(1,list(a).path("totalElements").asInt());assertEquals(1,count(a,pb));
    }
    @Test void concurrentDuplicatesHaveOneRowAndNoServerErrors() throws Exception {
        var a=account();var b=account();long id=postAs(b);
        var pool=Executors.newFixedThreadPool(4);
        try {
            for(boolean saved:List.of(true,false)) {
                var gate=new CountDownLatch(1);var futures=new ArrayList<Future<Integer>>();
                for(int i=0;i<4;i++) futures.add(pool.submit(()-> {gate.await();return mvc.perform((saved?post(save(id)):delete(save(id)))
                    .header("Authorization","Bearer "+a.token())).andReturn().getResponse().getStatus();}));
                gate.countDown();for(var future:futures) assertEquals(200,future.get(20,TimeUnit.SECONDS));
                assertEquals(saved?1:0,count(a,id));
            }
        } finally {pool.shutdownNow();}
    }
    @Test void authBoundsAndHiddenOwnPostCannotBeSaved() throws Exception {
        var a=account();long id=postAs(a);
        for(var request:List.of(get("/api/v1/posts/saved"),post(save(id)),delete(save(id)))) call(null,request,401);
        call(null,get("/api/v1/posts/saved").header("Authorization","Bearer invalid"),401);
        call(a,get("/api/v1/posts/saved").param("size","51"),400);
        call(a,get("/api/v1/posts/saved").param("size","abc"),400);
        call(a,get("/api/v1/posts/saved").param("page","2147483648"),400);
        call(a,post("/api/v1/posts/invalid/save"),400);
        call(a,get("/api/v1/posts/saved").param("page","-1"),400);
        call(a,post(save(0)),400);call(a,post(save(Long.MAX_VALUE)),404);
        jdbc.update("update posts set visibility='HIDDEN' where id=?",id);
        call(a,post(save(id)),404);
        var rows=call(a,get("/api/v1/posts/me"),200).path("content");
        for(var row:rows) if(row.path("id").asLong()==id) {assertFalse(row.path("canSave").asBoolean());assertFalse(row.path("isSaved").asBoolean());}
    }
    @Test void bookmarkStateIsBatchedOncePerFeedPage() throws Exception {
        var a=account(); for(int i=0;i<3;i++)postAs(a);
        clearInvocations(repository);
        call(a,get("/api/v1/posts"),200);
        verify(repository,times(1)).savedIds(eq(a.id()),anyCollection());
        verify(repository,never()).current(anyLong(),anyLong());
    }
}
