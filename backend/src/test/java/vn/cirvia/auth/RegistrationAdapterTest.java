package vn.cirvia.auth;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.support.DefaultListableBeanFactory;
import org.springframework.mail.MailSendException;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.mockito.ArgumentCaptor;
import vn.cirvia.auth.registration.*;
import java.security.SecureRandom;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class RegistrationAdapterTest {
    @Test void registrationDtosDoNotStringifyOtpOrCapability() {
        String id = "afac1715-4000-4000-8000-000000000001";
        assertEquals("VerifyRegistrationRequest[redacted]", new VerifyRegistrationRequest(id, "000007").toString());
        assertEquals("ResendRegistrationRequest[redacted]", new ResendRegistrationRequest(id).toString());
        var now = java.time.Instant.now();
        assertEquals("RegistrationReceipt[redacted]", new RegistrationReceipt(id, "a***@cirvia.test", now, now, now, "test").toString());
    }

    @Test void sendsVietnameseOtpToEachSuppliedRecipientWithoutFixedTestAddress() {
        var beans = new DefaultListableBeanFactory();
        JavaMailSender sender = mock(JavaMailSender.class);
        beans.registerSingleton("mail", sender);
        var adapter = new SmtpRegistrationMailer(beans.getBeanProvider(JavaMailSender.class), "sender@cirvia.test");
        adapter.sendCode("first@cirvia.test", "000007");
        adapter.sendCode("second@cirvia.test", "000008");
        var messages = ArgumentCaptor.forClass(SimpleMailMessage.class);
        verify(sender, times(2)).send(messages.capture());
        assertArrayEquals(new String[]{"first@cirvia.test"}, messages.getAllValues().get(0).getTo());
        assertArrayEquals(new String[]{"second@cirvia.test"}, messages.getAllValues().get(1).getTo());
        assertTrue(messages.getAllValues().get(0).getSubject().contains("Cirvia"));
        assertTrue(messages.getAllValues().get(0).getText().contains("000007"));
        assertTrue(messages.getAllValues().get(0).getText().contains("5 phút"));
        assertTrue(messages.getAllValues().get(0).getText().contains("Không chia sẻ"));
    }

    @Test void cryptoPadsZerosAndBindsCodeToRequest() {
        SecureRandom random = mock(SecureRandom.class);
        when(random.nextInt(1_000_000)).thenReturn(7);
        var crypto = new RegistrationCrypto("test-only-key-longer-than-32-bytes-not-runtime", random);
        assertEquals("000007", crypto.newCode());
        String hash = crypto.hmac("otp:request-one:000007");
        assertTrue(crypto.matches(hash, "request-one", "000007"));
        assertFalse(crypto.matches(hash, "request-two", "000007"));
        assertFalse(crypto.matches(hash, "request-one", "000008"));
    }

    @Test void missingSecretFailsClosed() {
        var crypto = new RegistrationCrypto("", new SecureRandom());
        assertThrows(RegistrationException.class, crypto::requireConfigured);
    }

    @Test void smtpFailureIsSanitizedAndNoMailBeanCannotPretendSuccess() {
        var beans = new DefaultListableBeanFactory();
        var missing = new SmtpRegistrationMailer(beans.getBeanProvider(JavaMailSender.class), "from@cirvia.test");
        assertThrows(RegistrationException.class, () -> missing.sendCode("to@cirvia.test", "000007"));
        JavaMailSender sender = mock(JavaMailSender.class);
        doThrow(new MailSendException("test-only sensitive transport diagnostics"))
                .when(sender).send(any(SimpleMailMessage.class));
        beans.registerSingleton("mail", sender);
        var configured = new SmtpRegistrationMailer(beans.getBeanProvider(JavaMailSender.class), "from@cirvia.test");
        RegistrationException failure = assertThrows(RegistrationException.class,
                () -> configured.sendCode("to@cirvia.test", "000007"));
        assertEquals("MAIL_UNAVAILABLE", failure.getCode());
        assertNull(failure.getCause());
        assertFalse(failure.getMessage().contains("diagnostics"));
    }
}
