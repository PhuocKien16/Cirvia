package vn.cirvia.auth.registration;

public interface RegistrationMailer {
    void sendCode(String email, String code);
    void sendExistingAccountNotice(String email);
    void requireConfigured();
    void sendPasswordResetCode(String email, String code);
}
