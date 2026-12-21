package vn.cirvia.moderation.service;

import com.fasterxml.jackson.annotation.JsonAnySetter;
import jakarta.validation.constraints.*;
import java.time.*;
import java.util.*;
import java.util.concurrent.Semaphore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ForbiddenException;
import vn.cirvia.moderation.*;
import vn.cirvia.moderation.config.ModerationProperties;

/** Sandbox: deliberately has no dependency on a content/history/report/notification repository. */
@Service
@PreAuthorize("hasRole('ADMIN')")
public class ModerationTestLabService {
    public record Request(@NotBlank @Pattern(regexp="[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}") String clientRequestId,
            @NotBlank @Size(max=3000) String text,@AssertTrue boolean synthetic) {
        @JsonAnySetter public void unknown(String key,Object ignored) {throw new BadRequestException("Yêu cầu Test Lab có trường không được hỗ trợ.");}
        @Override public String toString(){return "TestLabRequest[content redacted]";}
    }
    public record Response(String clientRequestId,ModerationProvider.Result provider,ModerationAnalysis.Decision decision,
            Instant evaluatedAt,String configuredModel,String redactionVersion,boolean sandbox,boolean persisted) {}
    public static final class LabFailure extends RuntimeException {
        private final String code;private final int status;
        public LabFailure(String code,int status){super("Chưa thể thực hiện phân tích thử nghiệm.");this.code=code;this.status=status;}
        public String code(){return code;}public int status(){return status;}
    }
    private record Key(long actor,UUID request) {}
    private static final class Entry {
        final String fingerprint;final Instant created;Response response;
        Entry(String fingerprint,Instant created){this.fingerprint=fingerprint;this.created=created;}
    }
    private final ModerationProvider provider;private final ModerationProperties properties;private final ModerationPolicy policy;private final Clock clock;
    private final Map<Key,Entry> cache=new HashMap<>();
    private final Map<Long,ArrayDeque<Instant>> admissions=new HashMap<>();
    private final Semaphore concurrent=new Semaphore(2);
    @Autowired public ModerationTestLabService(ModerationProvider provider,ModerationProperties properties,ModerationPolicy policy) {
        this(provider,properties,policy,Clock.systemUTC());
    }
    public ModerationTestLabService(ModerationProvider provider,ModerationProperties properties,ModerationPolicy policy,Clock clock) {
        this.provider=provider;this.properties=properties;this.policy=policy;this.clock=clock;
    }
    public Response analyze(Long actor,Request request) {
        if(actor==null||actor<1)throw new ForbiddenException("Cần phiên quản trị hợp lệ.");
        if(request==null||!request.synthetic()||request.text()==null||request.text().isBlank()||request.text().length()>3000
                ||request.clientRequestId()==null||!request.clientRequestId().matches("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"))
            throw new BadRequestException("Chỉ nhập văn bản tổng hợp không chứa dữ liệu cá nhân, tối đa 3000 đơn vị UTF-16, cùng mã yêu cầu UUID.");
        Key key=new Key(actor,UUID.fromString(request.clientRequestId()));String fingerprint=ModerationEngine.fingerprint(request.text());Entry entry;
        synchronized(cache) {
            Instant now=clock.instant();
            cache.entrySet().removeIf(e->e.getValue().response!=null&&e.getValue().created.isBefore(now.minus(Duration.ofMinutes(15))));
            var old=cache.get(key);
            if(old!=null) {
                if(!old.fingerprint.equals(fingerprint))throw new LabFailure("TEST_LAB_REQUEST_CONFLICT",409);
                if(old.response==null)throw new LabFailure("TEST_LAB_IN_PROGRESS",409);
                return old.response;
            }
            admissions.values().forEach(times->{while(!times.isEmpty()&&!times.peekFirst().isAfter(now.minus(Duration.ofHours(1))))times.removeFirst();});
            admissions.entrySet().removeIf(e->e.getValue().isEmpty());
            if(cache.size()>=256||!admissions.containsKey(actor)&&admissions.size()>=256)throw new LabFailure("TEST_LAB_CAPACITY",429);
            var times=admissions.computeIfAbsent(actor,ignored->new ArrayDeque<>());
            if(times.size()>=20||times.stream().filter(t->t.isAfter(now.minusSeconds(60))).count()>=6)throw new LabFailure("TEST_LAB_RATE_LIMITED",429);
            if(!concurrent.tryAcquire())throw new LabFailure("TEST_LAB_BUSY",429);
            times.addLast(now);entry=new Entry(fingerprint,now);cache.put(key,entry);
        }
        try {
            ModerationProvider.Result result;
            try {
                result=!properties.enabled()?ModerationProvider.Result.unavailable("DISABLED",0)
                        :properties.apiKey()==null||properties.apiKey().isBlank()?ModerationProvider.Result.unavailable("MISSING_API_KEY",0)
                        :Objects.requireNonNull(provider.analyze(request.text()));
            } catch(RuntimeException failure) { result=ModerationProvider.Result.failure(ModerationProvider.Status.FAILED,"PROVIDER_FAILURE",0); }
            var response=new Response(key.request().toString(),result,policy.evaluate(result),clock.instant(),properties.model(),TextRedactor.VERSION,true,false);
            synchronized(cache){entry.response=response;}
            return response;
        } finally {concurrent.release();}
    }
}
