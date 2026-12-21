package vn.cirvia.auth;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.test.web.servlet.*;
import org.springframework.http.MediaType;
import vn.cirvia.auth.dto.RegisterRequest;
import java.util.Map;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

public final class RegistrationTestSupport {
    private RegistrationTestSupport() { }

    public static ResultActions verified(MockMvc mvc, ObjectMapper json, RegisterRequest request) throws Exception {
        MvcResult receipt = mvc.perform(post("/api/v1/auth/register").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(request))).andExpect(status().isAccepted()).andReturn();
        String id = json.readTree(receipt.getResponse().getContentAsByteArray()).path("registrationId").asText();
        String code = RegistrationTestMailConfiguration.RecordingMailer.codes.remove(request.getEmail());
        if (code == null) throw new AssertionError("Test mail did not receive a new registration code");
        return mvc.perform(post("/api/v1/auth/register/verify").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("registrationId", id, "otp", code))))
                .andExpect(status().isOk());
    }
}
