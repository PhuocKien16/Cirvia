package vn.cirvia.auth.password;

import jakarta.validation.constraints.*;
import java.util.Locale;

public final class PasswordRequests {
    private PasswordRequests() { }

    public record Forgot(
            @NotBlank(message = "Vui lòng nhập email") @Email(message = "Email không hợp lệ")
            @Size(max = 255, message = "Email không được vượt quá 255 ký tự") String email) {
        public Forgot { if (email != null) email = email.trim().toLowerCase(Locale.ROOT); }
        @Override public String toString() { return "ForgotPassword[redacted]"; }
    }

    public record Resend(@NotBlank @Size(min = 36, max = 36) String requestId) {
        @Override public String toString() { return "ResendPasswordOtp[redacted]"; }
    }

    public record Verify(@NotBlank @Size(min = 36, max = 36) String requestId,
            @NotBlank @Pattern(regexp = "[0-9]{6}", message = "Vui lòng nhập đủ 6 chữ số") String otp) {
        @Override public String toString() { return "VerifyPasswordOtp[redacted]"; }
    }

    public record Reset(@NotBlank @Pattern(regexp = "pr_[A-Za-z0-9_-]{43}", message = "Yêu cầu đặt lại mật khẩu không hợp lệ") String resetToken,
            @NotBlank(message = "Vui lòng nhập mật khẩu mới")
            @Size(min = 8, max = 128, message = "Mật khẩu phải từ 8 đến 128 ký tự") String newPassword) {
        @Override public String toString() { return "ResetPassword[redacted]"; }
    }

    public record Change(@NotBlank(message = "Vui lòng nhập mật khẩu hiện tại")
            @Size(max = 128, message = "Mật khẩu hiện tại không hợp lệ") String currentPassword,
            @NotBlank(message = "Vui lòng nhập mật khẩu mới")
            @Size(min = 8, max = 128, message = "Mật khẩu phải từ 8 đến 128 ký tự") String newPassword) {
        @Override public String toString() { return "ChangePassword[redacted]"; }
    }
}
