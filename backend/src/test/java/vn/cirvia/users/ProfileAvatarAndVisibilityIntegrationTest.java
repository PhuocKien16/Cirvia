package vn.cirvia.users;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.repository.UserRepository;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;
import java.util.HashSet;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class ProfileAvatarAndVisibilityIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired PostRepository posts;

    private JsonNode account() throws Exception {
        String email = "profile_" + UUID.randomUUID() + "@cirvia.vn";
        vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json,
                new vn.cirvia.auth.dto.RegisterRequest(email, "ProfileTest@2026!", "Ban đầu"));
        return json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(java.util.Map.of("email", email, "password", "ProfileTest@2026!"))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray());
    }

    public static byte[] png() throws Exception {
        var output = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(2, 2, BufferedImage.TYPE_INT_RGB), "png", output);
        return output.toByteArray();
    }

    @Test
    void avatarOwnershipFailuresPersistenceAndPrivilegeInjection() throws Exception {
        var a = account();
        var b = account();
        long id = a.path("user").path("id").asLong();
        String token = a.path("token").asText();
        String tokenB = b.path("token").asText();
        byte[] png = png();
        mvc.perform(multipart("/api/v1/media/upload")
                .file(new MockMultipartFile("file", "a.png", "image/png", png)))
                .andExpect(status().isForbidden());

        String url = json.readTree(mvc.perform(multipart("/api/v1/media/upload")
                .file(new MockMultipartFile("file", "a.png", "image/png", png))
                .header("Authorization", "Bearer " + token))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray())
                .path("url").asText();
        try {
            mvc.perform(get(url)).andExpect(status().isNotFound());
            mvc.perform(get(url).header("Authorization","Bearer "+token)).andExpect(status().isOk()).andExpect(content().bytes(png));
            String body = json.writeValueAsString(java.util.Map.of(
                    "displayName", "Tên mới", "bio", "Giới thiệu", "avatarId", url,
                    "id", b.path("user").path("id").asLong(), "email", "hacked@cirvia.vn",
                    "role", "ADMIN", "status", "SUSPENDED", "passwordHash", "malicious"));
            mvc.perform(patch("/api/v1/users/me").header("Authorization", "Bearer " + token)
                    .contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(id))
                    .andExpect(jsonPath("$.role").value("USER")).andExpect(jsonPath("$.status").value("ACTIVE"));
            var saved = users.findById(id).orElseThrow();
            assertEquals("Tên mới", saved.getDisplayName());
            assertEquals(url, saved.getAvatarId());
            mvc.perform(get(url)).andExpect(status().isOk()).andExpect(content().bytes(png));
            assertNotEquals("malicious", saved.getPasswordHash());
            assertEquals(a.path("user").path("email").asText(), saved.getEmail());

            // B cannot attach A's media or target A through an ID route.
            mvc.perform(patch("/api/v1/users/me").header("Authorization", "Bearer " + tokenB)
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(json.writeValueAsString(java.util.Map.of("displayName", "B", "avatarId", url))))
                    .andExpect(status().isBadRequest());
            mvc.perform(patch("/api/v1/users/" + id).header("Authorization", "Bearer " + tokenB)
                    .contentType(MediaType.APPLICATION_JSON).content("{\"displayName\":\"Hacked\"}"))
                    .andExpect(status().isMethodNotAllowed());

            for (var invalid : new MockMultipartFile[] {
                    new MockMultipartFile("file", "fake.jpg", "image/jpeg", "not an image".getBytes()),
                    new MockMultipartFile("file", "fake.png", "image/png", new byte[] {(byte)137,80,78,71}),
                    new MockMultipartFile("file", "wrong.jpg", "image/jpeg", png),
                    new MockMultipartFile("file", "empty.webp", "image/webp", new byte[0]),
                    new MockMultipartFile("file", "large.png", "image/png", new byte[5*1024*1024+1])
            }) {
                mvc.perform(multipart("/api/v1/media/upload").file(invalid)
                        .header("Authorization", "Bearer " + token))
                        .andExpect(status().isBadRequest());
            }
            mvc.perform(patch("/api/v1/users/me").header("Authorization", "Bearer " + token)
                    .contentType(MediaType.APPLICATION_JSON)
                    .content("{\"displayName\":\"Không lưu\",\"avatarId\":\"/uploads/../../secret.png\"}"))
                    .andExpect(status().isBadRequest());
            assertEquals(url, users.findById(id).orElseThrow().getAvatarId());
            assertEquals("Tên mới", users.findById(id).orElseThrow().getDisplayName());

            // Omitted avatar preserves it; empty bio clears it; a fresh /auth/me reads persistence.
            mvc.perform(patch("/api/v1/users/me").header("Authorization", "Bearer " + token)
                    .contentType(MediaType.APPLICATION_JSON).content("{\"displayName\":\"Tên mới\",\"bio\":\"\"}"))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.avatarId").value(url))
                    .andExpect(jsonPath("$.bio").isEmpty());
            mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + token))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.displayName").value("Tên mới"))
                    .andExpect(jsonPath("$.avatarId").value(url));
            mvc.perform(get("/api/v1/users/" + id).header("Authorization", "Bearer " + tokenB))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.email").doesNotExist())
                    .andExpect(jsonPath("$.passwordHash").doesNotExist()).andExpect(jsonPath("$.status").doesNotExist())
                    .andExpect(jsonPath("$.role").doesNotExist()).andExpect(jsonPath("$.sessions").doesNotExist());
            mvc.perform(get("/api/v1/users/" + id)).andExpect(status().isForbidden());
        } finally {
            Files.deleteIfExists(Path.of("." + url));
        }
    }

    @Test
    void acceptsRealJpegAndWebpButRejectsBrokenCompressedData() throws Exception {
        var a = account();
        String token = a.path("token").asText();
        var jpeg = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(2, 2, BufferedImage.TYPE_INT_RGB), "jpeg", jpeg);
        byte[] webp = java.util.Base64.getDecoder().decode(
                "UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA");
        assertNotNull(ImageIO.read(new java.io.ByteArrayInputStream(webp)));
        for (var file : new MockMultipartFile[] {
                new MockMultipartFile("file", "real.jpg", "image/jpeg", jpeg.toByteArray()),
                new MockMultipartFile("file", "real.webp", "image/webp", webp)
        }) {
            String url = json.readTree(mvc.perform(multipart("/api/v1/media/upload").file(file)
                    .header("Authorization", "Bearer " + token))
                    .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray()).path("url").asText();
            try {
                mvc.perform(get(url)).andExpect(status().isNotFound());
                mvc.perform(get(url).header("Authorization","Bearer "+token)).andExpect(status().isOk()).andExpect(content().bytes(file.getBytes()));
            } finally {
                Files.deleteIfExists(Path.of("." + url));
            }
        }
        byte[] forged = java.util.Arrays.copyOf(webp, webp.length);
        java.util.Arrays.fill(forged, 30, forged.length, (byte) 0xff);
        mvc.perform(multipart("/api/v1/media/upload")
                .file(new MockMultipartFile("file", "forged.webp", "image/webp", forged))
                .header("Authorization", "Bearer " + token)).andExpect(status().isBadRequest());
    }

    @Test
    void paginationKeepsHiddenPostsPrivateAndCountsPublishedPosts() throws Exception {
        var a = account();
        var b = account();
        String token = a.path("token").asText();
        String tokenB = b.path("token").asText();
        long id = a.path("user").path("id").asLong();
        long hiddenId = 0;
        for (int n = 0; n < 25; n++) {
            long postId = json.readTree(mvc.perform(post("/api/v1/posts").header("Authorization", "Bearer " + token)
                    .contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"Bài " + n + "\"}"))
                    .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray()).path("id").asLong();
            if (n < 2) {
                var post = posts.findById(postId).orElseThrow();
                post.setVisibility(n == 0 ? PostVisibility.HIDDEN : PostVisibility.DELETED);
                posts.saveAndFlush(post);
                if (n == 0) hiddenId = postId;
            }
        }
        mvc.perform(get("/api/v1/posts/me?size=100").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.totalElements").value(24))
                .andExpect(jsonPath("$.content[?(@.visibility == 'HIDDEN')]").isNotEmpty());
        var seen = new HashSet<Long>();
        for (int page = 0; page < 3; page++) {
            var response = json.readTree(mvc.perform(get("/api/v1/users/" + id + "/posts?page=" + page + "&size=10")
                    .header("Authorization", "Bearer " + tokenB))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.totalElements").value(23))
                    .andExpect(jsonPath("$.totalPages").value(3))
                    .andExpect(jsonPath("$.content[0].authorEmail").doesNotExist())
                    .andReturn().getResponse().getContentAsByteArray());
            for (var post : response.path("content")) {
                assertEquals(id, post.path("authorId").asLong());
                assertNotEquals(hiddenId, post.path("id").asLong());
                assertTrue(seen.add(post.path("id").asLong()));
            }
        }
        assertEquals(23, seen.size());
        mvc.perform(get("/api/v1/users/" + id).header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk()).andExpect(jsonPath("$.totalPostCount").value(23));
        mvc.perform(get("/api/v1/posts/" + hiddenId).header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/users/" + id + "/posts?page=-1").header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/users/" + id + "/posts?size=101").header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isBadRequest());
    }
}
