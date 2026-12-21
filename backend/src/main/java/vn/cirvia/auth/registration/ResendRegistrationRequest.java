package vn.cirvia.auth.registration;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record ResendRegistrationRequest(
        @NotBlank @Pattern(regexp = "[0-9a-fA-F-]{36}", message = "Yêu cầu xác thực không hợp lệ.") String registrationId) {
    @Override public String toString() { return "ResendRegistrationRequest[redacted]"; }
}
