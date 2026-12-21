package vn.cirvia.moderation.service;

import java.time.*;
import java.util.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.moderation.*;
import vn.cirvia.moderation.config.ModerationProperties;
import vn.cirvia.moderation.repository.ModerationHistoryRepository;
import vn.cirvia.moderation.repository.ModerationHistoryRepository.*;

@Service
@PreAuthorize("hasRole('ADMIN')")
public class AdminModerationService {
    public enum SourceState { CURRENT, EDITED, DELETED, PARENT_DELETED, UNAVAILABLE, ANALYSIS_SUPERSEDED }
    public record Status(boolean enabled,boolean keyConfigured,String model,String storageState,
            boolean observeOnly,boolean rankingEnabled,String ruleVersion,int pendingInProcess,int persistencePending,boolean retrySupported) {}
    public record Summary(long id,long jobId,String targetType,long targetId,Long postId,Long authorId,
            String authorName,String excerpt,String publicationStatus,boolean contentAvailable,boolean sourceCurrent,SourceState sourceState,
            String analysisStatus,Boolean providerFlagged,String recommendedAction,String priorityLevel,Double riskPriorityScore,
            Double highestCategoryScore,List<String> detectedCategories,String model,String ruleVersion,Instant evaluatedAt,
            Instant validUntil,String errorCode,String jobStatus,int analysisAttempt) {}
    public record Detail(Summary analysis,String contentText,String contentFingerprint,String configuredModel,
            String redactionVersion,String providerRequestId,int providerAttempts,Map<String,Boolean> categoryFlags,
            Map<String,Double> categoryScores,Map<String,List<String>> categoryAppliedInputTypes,List<String> reasonCodes) {}
    public record Page(List<Summary> content,long totalElements,long totalPages,int number,int size) {}
    public record Statistics(long totalRecords,long completed,long needsReview,long highPriority,long failed,long unavailable,String view,Instant asOf) {}
    public static final class StorageUnavailable extends RuntimeException {
        private final String code;
        public StorageUnavailable(String code) { super("Lịch sử AI chưa thể truy vấn.");this.code=code; }
        public String code() { return code; }
    }
    private final ModerationHistoryRepository history;
    private final DurableModerationService pipeline;
    private final ModerationProperties properties;
    private final ModerationPolicy policy;
    private final vn.cirvia.moderation.repository.ModerationRequestRepository requests;
    public AdminModerationService(ModerationHistoryRepository history,DurableModerationService pipeline,ModerationProperties properties,ModerationPolicy policy) {
        this(history,pipeline,properties,policy,null);
    }
    @org.springframework.beans.factory.annotation.Autowired
    public AdminModerationService(ModerationHistoryRepository history,DurableModerationService pipeline,ModerationProperties properties,ModerationPolicy policy,
            vn.cirvia.moderation.repository.ModerationRequestRepository requests) {
        this.history=history;this.pipeline=pipeline;this.properties=properties;this.policy=policy;this.requests=requests;
    }
    public Status status() {
        return new Status(properties.enabled(),properties.apiKey()!=null&&!properties.apiKey().isBlank(),properties.model(),history.readiness(),
                true,properties.ranking().enabled(),policy.identity(),pipeline.pendingCount(),pipeline.persistencePendingCount(),requests!=null&&requests.available());
    }
    private void ready() { String state=history.readiness();if(!"READY".equals(state))throw new StorageUnavailable(state); }
    @Transactional(readOnly=true)
    public QueuePage queue(Map<String,String> values) {
        ready();var f=filter(values);
        return history.queue(new QueueFilter(f.page(),f.size(),f.targetType(),choice(values.get("jobStatus"),Set.of("QUEUED","PROCESSING","COMPLETED","FAILED","SUPERSEDED")),f.model()));
    }
    @Transactional(readOnly=true)
    public Page list(Filter filter) {
        ready();var stats=history.statistics(filter);var rows=history.list(filter).stream().map(this::summary).toList();
        return new Page(rows,stats.totalRecords(),(stats.totalRecords()+filter.size()-1)/filter.size(),filter.page(),filter.size());
    }
    @Transactional(readOnly=true)
    public Statistics statistics(Filter filter) {
        ready();var s=history.statistics(filter);
        return new Statistics(s.totalRecords(),s.completed(),s.needsReview(),s.highPriority(),s.failed(),s.unavailable(),filter.view(),Instant.now());
    }
    @Transactional(readOnly=true)
    public Detail detail(String value) {
        ready();long id;
        try { id=Long.parseLong(value);if(id<1)throw new IllegalArgumentException(); } catch(IllegalArgumentException failure) { throw invalid(); }
        var row=history.detail(id).orElseThrow(()->new ResourceNotFoundException("Không tìm thấy bản phân tích."));var summary=summary(row);
        String text=summary.sourceCurrent()&&summary.contentAvailable()?pipeline.source(row.job().type(),row.job().targetId()).map(ModerationContent::text).orElse(null):null;
        return new Detail(summary,text,row.job().fingerprint(),row.job().model(),row.job().redactionVersion(),row.provider().providerRequestId(),
                row.provider().attempts(),row.provider().categoryFlags(),row.provider().categoryScores(),row.provider().categoryAppliedInputTypes(),row.decision().reasonCodes());
    }
    private Summary summary(Stored row) {
        var source=pipeline.source(row.job().type(),row.job().targetId()).orElse(null);
        var sourceState=sourceState(source,row.job().fingerprint(),row.job().status());
        boolean available=source!=null&&source.available()&&source.text()!=null;
        boolean current=sourceState==SourceState.CURRENT;
        String text=current?source.text():null;
        var categories=row.provider().categoryFlags().entrySet().stream().filter(e->Boolean.TRUE.equals(e.getValue())).map(Map.Entry::getKey).sorted().toList();
        Double peak=row.provider().categoryScores().isEmpty()?null:row.provider().categoryScores().values().stream().max(Double::compare).orElse(null);
        return new Summary(row.id(),row.job().id(),row.job().type().name(),row.job().targetId(),source==null?null:source.postId(),source==null?null:source.authorId(),
                source==null?null:source.authorName(),text==null?null:text.substring(0,Math.min(180,text.length())),source==null?null:source.visibility().name(),available,current,sourceState,
                row.provider().analysisStatus().name(),row.provider().providerFlagged(),row.decision().recommendedAction()==null?null:row.decision().recommendedAction().name(),
                row.decision().priorityLevel()==null?null:row.decision().priorityLevel().name(),row.decision().riskPriorityScore(),peak,categories,row.provider().model(),
                row.decision().ruleVersion(),row.evaluatedAt(),row.validUntil(),row.provider().errorCode(),row.job().status(),row.analysisAttempt());
    }
    private static SourceState sourceState(ModerationContent source,String fingerprint,String jobStatus) {
        if(source==null)return SourceState.UNAVAILABLE;
        if(source.availability()==ModerationContent.Availability.DELETED)return SourceState.DELETED;
        if(source.availability()==ModerationContent.Availability.PARENT_DELETED)return SourceState.PARENT_DELETED;
        if(!source.available()||source.text()==null)return SourceState.UNAVAILABLE;
        if(!ModerationEngine.fingerprint(source.text()).equals(fingerprint))return SourceState.EDITED;
        return "SUPERSEDED".equals(jobStatus)?SourceState.ANALYSIS_SUPERSEDED:SourceState.CURRENT;
    }
    public static Filter filter(Map<String,String> v) {
        try {
            int page=Integer.parseInt(v.getOrDefault("page","0")),size=Integer.parseInt(v.getOrDefault("size","10"));if(page<0||page>1000000||size<1||size>50)throw invalid();
            String q=v.getOrDefault("q","").strip();if(q.length()>120)throw invalid();
            String type=choice(v.get("targetType"),Set.of("POST","COMMENT")),state=choice(v.get("analysisStatus"),Set.of("COMPLETED","FAILED","UNAVAILABLE"));
            String priority=choice(v.get("priorityLevel"),Set.of("LOW","MEDIUM","HIGH")),action=choice(v.get("recommendedAction"),Set.of("ALLOW","WARNING","REVIEW"));
            String category=choice(v.get("category"),OpenAiModerationProvider.CATEGORIES),flag=choice(v.get("flagged"),Set.of("true","false"));
            String view=choice(v.getOrDefault("view","current"),Set.of("current","history"));if(view==null)view="current";
            String order=choice(v.getOrDefault("order","PRIORITY_DESC"),Set.of("PRIORITY_DESC","EVALUATED_AT_DESC"));if(order==null)order="PRIORITY_DESC";
            Instant from=time(v.get("from")),to=time(v.get("to"));if(from!=null&&to!=null&&!from.isBefore(to))throw invalid();
            String model=v.get("model");if(model!=null&&model.isBlank())model=null;
            if(model!=null&&!model.matches("[A-Za-z0-9._:-]{1,200}"))throw invalid();
            return new Filter(page,size,q,type,state,priority,action,flag==null?null:Boolean.valueOf(flag),category,view,order,from,to,model);
        } catch(NumberFormatException|DateTimeException failure) { throw invalid(); }
    }
    private static String choice(String value,Set<String> allowed) { if(value==null||value.isBlank())return null;if(!allowed.contains(value))throw invalid();return value; }
    private static Instant time(String value) { return value==null||value.isBlank()?null:OffsetDateTime.parse(value).toInstant(); }
    private static BadRequestException invalid() { return new BadRequestException("Bộ lọc, mã hoặc khoảng thời gian phân tích AI không hợp lệ."); }
}
