package vn.cirvia.auth;

import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.support.DefaultListableBeanFactory;
import org.springframework.mail.*;
import org.springframework.mail.javamail.JavaMailSender;
import vn.cirvia.auth.registration.*;
import vn.cirvia.auth.password.*;
import java.time.Instant;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class PasswordRecoveryMailerTest {
    @Test void reusesSmtpTransportButKeepsRecoveryTemplateAndRecipientsDistinct() {
        var beans=new DefaultListableBeanFactory(); JavaMailSender sender=mock(JavaMailSender.class);
        beans.registerSingleton("mail",sender);
        var adapter=new SmtpRegistrationMailer(beans.getBeanProvider(JavaMailSender.class),"sender@cirvia.test");
        adapter.requireConfigured();adapter.sendPasswordResetCode("first@cirvia.test","000042");
        adapter.sendPasswordResetCode("second@cirvia.test","000043");
        var messages=ArgumentCaptor.forClass(SimpleMailMessage.class);verify(sender,times(2)).send(messages.capture());
        assertArrayEquals(new String[]{"first@cirvia.test"},messages.getAllValues().get(0).getTo());
        assertArrayEquals(new String[]{"second@cirvia.test"},messages.getAllValues().get(1).getTo());
        var message=messages.getAllValues().get(0);
        assertTrue(message.getSubject().contains("đặt lại mật khẩu"));assertTrue(message.getText().contains("000042"));
        assertTrue(message.getText().contains("5 phút"));assertTrue(message.getText().contains("Không chia sẻ"));
    }

    @Test void smtpErrorsAndRecoveryDtosDoNotExposeGrantCodeOrTransportDetails() {
        var beans=new DefaultListableBeanFactory();var missing=new SmtpRegistrationMailer(beans.getBeanProvider(JavaMailSender.class),"");
        assertThrows(RegistrationException.class,missing::requireConfigured);
        JavaMailSender sender=mock(JavaMailSender.class);beans.registerSingleton("mail",sender);
        doThrow(new MailSendException("private-fixture-diagnostics")).when(sender).send(any(SimpleMailMessage.class));
        var adapter=new SmtpRegistrationMailer(beans.getBeanProvider(JavaMailSender.class),"sender@cirvia.test");
        var error=assertThrows(RegistrationException.class,()->adapter.sendPasswordResetCode("owner@cirvia.test","000042"));
        assertNull(error.getCause());assertFalse(error.getMessage().contains("diagnostics"));
        var now=Instant.now();assertEquals("PasswordResetGrant[redacted]",new PasswordResetGrant("fixture-grant",now,now).toString());
        assertEquals("PasswordRecoveryReceipt[redacted]",new PasswordRecoveryReceipt("fixture-id",now,now,now,"fixture").toString());
        assertEquals("ForgotPassword[redacted]",new PasswordRequests.Forgot("owner@cirvia.test").toString());
    }
}
