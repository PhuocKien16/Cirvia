package vn.cirvia.media;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import javax.imageio.ImageIO;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

public final class MediaTestSupport {
    private MediaTestSupport() {}
    public static String upload(MockMvc mvc, ObjectMapper json, String token) throws Exception {
        var bytes = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(16, 12, BufferedImage.TYPE_INT_RGB), "png", bytes);
        var result = mvc.perform(multipart("/api/v1/media/upload")
                .file(new MockMultipartFile("file", "photo.png", "image/png", bytes.toByteArray()))
                .header("Authorization", "Bearer " + token)).andExpect(status().isCreated()).andReturn();
        return json.readTree(result.getResponse().getContentAsString()).get("url").asText();
    }
}
