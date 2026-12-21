package vn.cirvia.posts;

import com.fasterxml.jackson.databind.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import vn.cirvia.media.MediaTestSupport;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.repository.UserRepository;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class MultiplePostImagesIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired PostRepository posts;
    @Autowired UserRepository users;
    @Autowired org.springframework.jdbc.core.JdbcTemplate jdbc;
    String token;

    @BeforeEach void login() throws Exception {
        token = login("user@cirvia.vn", "User@Cirvia2026!");
    }
    String login(String email, String password) throws Exception {
        return body(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("email", email, "password", password))))
                .andExpect(status().isOk())).get("token").asText();
    }
    JsonNode body(ResultActions action) throws Exception {
        return json.readTree(action.andReturn().getResponse().getContentAsString());
    }
    List<String> uploads(int count) throws Exception {
        var result = new ArrayList<String>();
        for (int index = 0; index < count; index++) result.add(MediaTestSupport.upload(mvc, json, token));
        return result;
    }
    ResultActions create(List<String> images) throws Exception {
        return mvc.perform(post("/api/v1/posts").header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("text", "Nội dung kiểm thử nhiều ảnh", "imageUrls", images))));
    }
    ResultActions edit(long id, Map<String, Object> fields) throws Exception {
        var values = new HashMap<String, Object>(fields); values.put("text", "Nội dung đã chỉnh sửa");
        return mvc.perform(patch("/api/v1/posts/" + id).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(values)));
    }
    List<String> urls(JsonNode result) {
        var values = new ArrayList<String>();
        result.get("media").forEach(item -> values.add(item.get("url").asText()));
        return values;
    }
    void cleanup(String url) throws Exception {
        mvc.perform(delete("/api/v1/media/uploads/" + url.substring("/uploads/".length()))
                .header("Authorization", "Bearer " + token)).andExpect(status().isNoContent());
    }

    @Test void acceptsZeroToFiveInExactOrderAndRejectsSixAndDuplicates() throws Exception {
        var images = uploads(6);
        for (int count = 0; count <= 5; count++) {
            var wanted = images.subList(0, count);
            var saved = body(create(wanted).andExpect(status().isCreated()));
            assertEquals(wanted, urls(saved));
            if (count == 0) assertTrue(saved.get("imageUrl").isNull());
            else assertEquals(wanted.get(0), saved.get("imageUrl").asText());
        }
        create(images).andExpect(status().isBadRequest());
        create(List.of(images.get(0), images.get(0))).andExpect(status().isBadRequest());
        create(List.of("https://unowned.invalid/image.png")).andExpect(status().isBadRequest());
    }

    @Test void retainsIdsReordersRemovesAddsAndClearsOnlyOnSuccessfulSave() throws Exception {
        var images = uploads(5);
        var saved = body(create(images).andExpect(status().isCreated()));
        long id = saved.get("id").asLong();
        var replacement = MediaTestSupport.upload(mvc, json, token);
        var wanted = List.of(images.get(4), images.get(2), replacement, images.get(0));
        var changed = body(edit(id, Map.of("imageUrls", wanted)).andExpect(status().isOk()));
        assertEquals(wanted, urls(changed));
        assertEquals(saved.get("media").get(4).get("id"), changed.get("media").get(0).get("id"));
        assertEquals(saved.get("media").get(0).get("id"), changed.get("media").get(3).get("id"));
        var bad = new ArrayList<>(images); bad.add(replacement);
        edit(id, Map.of("imageUrls", bad)).andExpect(status().isBadRequest());
        assertEquals(wanted, urls(body(mvc.perform(get("/api/v1/posts/" + id)
                .header("Authorization", "Bearer " + token)).andExpect(status().isOk()))));
        var cleared = body(edit(id, Map.of("imageUrls", List.of())).andExpect(status().isOk()));
        assertTrue(cleared.get("imageUrl").isNull()); assertTrue(cleared.get("media").isEmpty());
    }

    @Test void legacyFallbackAndLegacyUpdatesDoNotLoseUnseenImages() throws Exception {
        var author = users.findByEmail("user@cirvia.vn").orElseThrow();
        var legacy = posts.saveAndFlush(new Post(author, "Bài cũ", "/uploads/existing-legacy.jpg", null));
        var old = body(mvc.perform(get("/api/v1/posts/" + legacy.getId())
                .header("Authorization", "Bearer " + token)).andExpect(status().isOk()));
        assertEquals(List.of("/uploads/existing-legacy.jpg"), urls(old));
        assertTrue(old.get("media").get(0).get("id").isNull());
        edit(legacy.getId(), Map.of()).andExpect(status().isOk()).andExpect(jsonPath("$.imageUrl").value("/uploads/existing-legacy.jpg"));
        var images = uploads(3);
        var saved = body(create(images).andExpect(status().isCreated())); long id = saved.get("id").asLong();
        assertEquals(images, urls(body(edit(id, Map.of()).andExpect(status().isOk()))));
        var fresh = MediaTestSupport.upload(mvc, json, token);
        assertEquals(List.of(fresh, images.get(1), images.get(2)),
                urls(body(edit(id, Map.of("imageUrl", fresh)).andExpect(status().isOk()))));
        assertEquals(images.subList(1, 3), urls(body(edit(id, Map.of("removeImage", true)).andExpect(status().isOk()))));
    }

    @Test void foreignOwnershipInvalidFilesAndConflictingPayloadsAreRejected() throws Exception {
        var image = MediaTestSupport.upload(mvc, json, token);
        var saved = body(create(List.of(image)).andExpect(status().isCreated())); long id = saved.get("id").asLong();
        var email = "d6a-" + UUID.randomUUID() + "@test.invalid";
        var registration = new vn.cirvia.auth.dto.RegisterRequest(email, "D6aTest@2026!", "D6A B");
        vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json, registration);
        String ownerToken = token; token = login(email, "D6aTest@2026!");
        create(List.of(image)).andExpect(status().isBadRequest());
        edit(id, Map.of("imageUrls", List.of())).andExpect(status().isForbidden());
        mvc.perform(delete("/api/v1/media/uploads/" + image.substring(9))
                .header("Authorization", "Bearer " + token)).andExpect(status().isBadRequest());
        token = ownerToken;
        edit(id, Map.of("imageUrls", List.of(), "removeImage", true)).andExpect(status().isBadRequest());
        mvc.perform(multipart("/api/v1/media/upload")
                .file(new MockMultipartFile("file", "unsafe.png", "image/png", "not an image".getBytes()))
                .header("Authorization", "Bearer " + token)).andExpect(status().isBadRequest());
        mvc.perform(multipart("/api/v1/media/upload")
                .file(new MockMultipartFile("file", "huge.png", "image/png", new byte[5 * 1024 * 1024 + 1]))
                .header("Authorization", "Bearer " + token)).andExpect(status().isBadRequest());
    }

    @Test void cleanupOnlyUnusedNewUploadsAndNeverCommittedPostOrAvatar() throws Exception {
        var staged = MediaTestSupport.upload(mvc, json, token);
        cleanup(staged); cleanup(staged);
        create(List.of(staged)).andExpect(status().isBadRequest());
        var used = MediaTestSupport.upload(mvc, json, token);
        create(List.of(used)).andExpect(status().isCreated());
        mvc.perform(delete("/api/v1/media/uploads/" + used.substring(9))
                .header("Authorization", "Bearer " + token)).andExpect(status().isBadRequest());
        var avatar = MediaTestSupport.upload(mvc, json, token);
        mvc.perform(patch("/api/v1/users/me").header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(
                        Map.of("displayName", "D6A User", "avatarId", avatar)))).andExpect(status().isOk());
        mvc.perform(delete("/api/v1/media/uploads/" + avatar.substring(9))
                .header("Authorization", "Bearer " + token)).andExpect(status().isBadRequest());
    }

    @Test void nextUploadRecoversExpiredUnusedLeaseButRetainsClaimedImages() throws Exception {
        var unused = MediaTestSupport.upload(mvc, json, token);
        var used = MediaTestSupport.upload(mvc, json, token);
        create(List.of(used)).andExpect(status().isCreated());
        jdbc.update("update media_uploads set created_at=? where url in (?,?)",
                java.sql.Timestamp.from(java.time.Instant.now().minus(25, java.time.temporal.ChronoUnit.HOURS)), unused, used);
        MediaTestSupport.upload(mvc, json, token);
        assertEquals(0, jdbc.queryForObject("select count(*) from media_uploads where url=?", Integer.class, unused));
        assertEquals(1, jdbc.queryForObject("select count(*) from media_uploads where url=?", Integer.class, used));
    }

    @Test void feedOwnPublicSavedAndDetailExposeSameOrderWithoutPrivateFields() throws Exception {
        var images = uploads(5);
        var saved = body(create(images).andExpect(status().isCreated())); long id = saved.get("id").asLong();
        long authorId = saved.get("authorId").asLong();
        mvc.perform(post("/api/v1/posts/" + id + "/save").header("Authorization", "Bearer " + token)).andExpect(status().isOk());
        for (String path : List.of("/posts", "/posts/me", "/posts/saved", "/users/" + authorId + "/posts")) {
            var page = body(mvc.perform(get("/api/v1" + path).param("size", "50")
                    .header("Authorization", "Bearer " + token)).andExpect(status().isOk()));
            JsonNode found = null;
            for (var row : page.get("content")) if (row.get("id").asLong() == id) found = row;
            assertNotNull(found); assertEquals(images, urls(found));
            if (path.startsWith("/users/")) assertFalse(found.has("authorEmail"));
        }
    }
}
