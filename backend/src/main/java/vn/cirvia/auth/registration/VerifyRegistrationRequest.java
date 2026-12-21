package vn.cirvia.auth.registration;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record VerifyRegistrationRequest(
        @NotBlank @Pattern(regexp = "[0-9a-fA-F-]{36}", message = "Yêu cầu xác thực không hợp lệ.") String registrationId,
        @NotBlank @Pattern(regexp = "[0-9]{6}", message = "Mã xác thực gồm 6 chữ số.") String otp) {
    @Override public String toString() { return "VerifyRegistrationRequest[redacted]"; }
}
