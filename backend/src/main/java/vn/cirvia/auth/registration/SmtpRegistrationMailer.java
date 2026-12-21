package vn.cirvia.auth.registration;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

@Component
public class SmtpRegistrationMailer implements RegistrationMailer {
    private final ObjectProvider<JavaMailSender> sender;
    private final String from;

    public SmtpRegistrationMailer(ObjectProvider<JavaMailSender> sender,
                                  @Value("${app.registration.mail-from:}") String from) {
        this.sender = sender;
        this.from = from;
    }

    @Override
    public void sendCode(String email, String code) {
        send(email, "Cirvia — Mã xác thực email", "Mã xác thực đăng ký Cirvia của bạn: " + code
                + "\nMã có hiệu lực trong 5 phút và chỉ dùng một lần."
                + "\nKhông chia sẻ mã này với bất kỳ ai. Nếu không yêu cầu đăng ký, hãy bỏ qua email này.");
    }

    @Override
    public void requireConfigured() {
        if (sender.getIfAvailable() == null || from.isBlank()) throw new RegistrationException(
                HttpStatus.SERVICE_UNAVAILABLE, "MAIL_UNAVAILABLE", "Dịch vụ email chưa sẵn sàng. Vui lòng thử lại sau.");
    }

    @Override
    public void sendPasswordResetCode(String email, String code) {
        send(email, "Cirvia — Mã đặt lại mật khẩu", "Mã đặt lại mật khẩu Cirvia của bạn: " + code
                + "\nMã có hiệu lực trong 5 phút và chỉ dùng một lần để đặt lại mật khẩu."
                + "\nKhông chia sẻ mã này với bất kỳ ai. Nếu không yêu cầu, hãy bỏ qua email này.");
    }

    @Override
    public void sendExistingAccountNotice(String email) {
        send(email, "Cirvia — Yêu cầu đăng ký", "Cirvia nhận được yêu cầu đăng ký cho địa chỉ email này."
                + "\nNếu đã có tài khoản hoặc đang xác thực, hãy dùng luồng đăng nhập hoặc yêu cầu đang mở."
                + "\nTài khoản và mật khẩu hiện tại không thay đổi. Nếu không yêu cầu, hãy bỏ qua email này.");
    }

    private void send(String email, String subject, String body) {
        try {
            JavaMailSender mail = sender.getIfAvailable();
            if (mail == null || from.isBlank()) throw new IllegalStateException();
            SimpleMailMessage message = new SimpleMailMessage();
            message.setFrom(from);
            message.setTo(email);
            message.setSubject(subject);
            message.setText(body);
            mail.send(message);
        } catch (Exception ignored) {
            // SMTP exceptions can include addresses, credentials or message bodies.
            throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE, "MAIL_UNAVAILABLE",
                    "Chưa thể gửi email xác thực. Vui lòng thử lại sau.");
        }
    }
}
