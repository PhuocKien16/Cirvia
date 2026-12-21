package vn.cirvia.auth.service;

import io.jsonwebtoken.ExpiredJwtException;
import java.time.Instant;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.auth.repository.UserSessionRepository;
import vn.cirvia.common.security.*;
import vn.cirvia.users.entity.UserStatus;

/** One JWT/session/account policy shared by REST and realtime. No token is retained or logged. */
@Service
@Transactional(readOnly=true)
public class SessionAuthenticator {
    public record Identity(long userId,String sessionHash,Instant expiresAt) {
        @Override public String toString() { return "Identity[redacted]"; }
    }
    public record Verified(UserPrincipal principal,Identity identity) {
        @Override public String toString() { return "Verified[redacted]"; }
    }
    public static class Denied extends RuntimeException {
        private final String code;
        public Denied(String code) { super("Authentication unavailable"); this.code=code; }
        public String code() { return code; }
    }
    private final JwtTokenProvider tokens;
    private final UserSessionRepository sessions;
    public SessionAuthenticator(JwtTokenProvider tokens,UserSessionRepository sessions) { this.tokens=tokens;this.sessions=sessions; }
    public Verified authenticate(String raw) {
        if(raw==null || raw.isBlank() || raw.length()>4096)throw new Denied("AUTH_INVALID");
        long userId;Instant expiration;
        try { userId=tokens.getUserIdFromJWT(raw);expiration=tokens.getExpirationInstant(raw); }
        catch(ExpiredJwtException failure){throw new Denied("AUTH_EXPIRED");}
        catch(RuntimeException failure){throw new Denied("AUTH_INVALID");}
        String hash=TokenHashUtil.hashToken(raw);
        var session=sessions.findWithUserByTokenHash(hash).orElseThrow(()->new Denied("AUTH_INVALID"));
        if(!session.isActive() || session.getUser().getId()!=userId)throw new Denied("AUTH_INVALID");
        if(session.getUser().getStatus()!=UserStatus.ACTIVE)throw new Denied("AUTH_UNAVAILABLE");
        Instant expires=expiration.isBefore(session.getExpiresAt())?expiration:session.getExpiresAt();
        return new Verified(UserPrincipal.create(session.getUser()),new Identity(userId,hash,expires));
    }
    public boolean active(Identity identity) {
        if(identity==null || !identity.expiresAt().isAfter(Instant.now()))return false;
        return sessions.findWithUserByTokenHash(identity.sessionHash()).filter(s -> s.isActive()
                && s.getUser().getId()==identity.userId() && s.getUser().getStatus()==UserStatus.ACTIVE).isPresent();
    }
}
