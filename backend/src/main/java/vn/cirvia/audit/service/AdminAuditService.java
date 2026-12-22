package vn.cirvia.audit.service;

import java.nio.charset.StandardCharsets;
import java.time.DateTimeException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.*;
import java.util.regex.Pattern;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.audit.dto.AdminAuditDtos.*;
import vn.cirvia.audit.entity.AdminAuditEvent;
import vn.cirvia.audit.repository.AuditReadRepository;
import vn.cirvia.audit.repository.AuditReadRepository.QuerySpec;
import vn.cirvia.audit.repository.AdminAuditEventRepository;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.enforcement.repository.EnforcementRepository;
import vn.cirvia.moderation.repository.ModerationHistoryRepository;
import vn.cirvia.moderation.repository.ModerationRequestRepository;

@Service
public class AdminAuditService {

    public static final Set<String> ALLOWED_ACTIONS = Set.of(
            "ACCOUNT_LOCK",
            "ACCOUNT_UNLOCK",
            "CONTENT_HIDE",
            "CONTENT_RESTORE",
            "CONTENT_DELETE_REQUEST",
            "CONTENT_DELETE_CANCEL",
            "CONTENT_SOFT_DELETE",
            "REPORT_REVIEW",
            "REPORT_RESOLVE",
            "REPORT_DISMISS",
            "APPEAL_ACCEPT",
            "APPEAL_REJECT",
            "MODERATION_REANALYZE"
    );

    public static final Set<String> ALLOWED_TARGETS = Set.of(
            "USER",
            "POST",
            "COMMENT",
            "REPORT",
            "APPEAL",
            "MODERATION_JOB"
    );

    private static final Pattern BEARER_PATTERN = Pattern.compile("(?i)bearer\\s+[A-Za-z0-9._~+/-]+=*");
    private static final Pattern API_KEY_PATTERN = Pattern.compile("\\b(sk-[A-Za-z0-9_-]{12,}|eyJ[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,})\\b");
    private static final Pattern SECRET_VALUE = Pattern.compile(
            "(?i)\\b(password|passwd|api[_-]?key|secret|(?:access[_-]?|refresh[_-]?)?token)\\s*[:=]\\s*\\S+");
    private static final int MAX_EXPORT_ROWS = 1000;

    private final AdminAuditEventRepository auditRepository;
    private final AuditReadRepository reader;
    private final EnforcementRepository enforcementRepository;
    private final ModerationHistoryRepository moderationHistory;
    private final ModerationRequestRepository moderationRequests;

    public AdminAuditService(
            AdminAuditEventRepository auditRepository,
            AuditReadRepository reader,
            EnforcementRepository enforcementRepository,
            ModerationHistoryRepository moderationHistory,
            ModerationRequestRepository moderationRequests) {
        this.auditRepository = auditRepository;
        this.reader = reader;
        this.enforcementRepository = enforcementRepository;
        this.moderationHistory = moderationHistory;
        this.moderationRequests = moderationRequests;
    }

    /**
     * Records an administrative audit event atomically inside the active business transaction.
     * Propagation.MANDATORY guarantees that rolled-back business actions never persist audit records.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public AdminAuditEvent record(AuditRecordCommand command) {
        if (command == null || command.actorId() < 1 || command.targetId() < 1) {
            throw new IllegalArgumentException("Invalid audit actor or target identifier");
        }
        if (!ALLOWED_ACTIONS.contains(command.actionType()) || !ALLOWED_TARGETS.contains(command.targetType())) {
            throw new IllegalArgumentException("Unsupported audit action or target type");
        }
        AdminAuditEvent event = new AdminAuditEvent(
                command.actorId(),
                command.actionType(),
                command.targetType(),
                command.targetId(),
                sanitizeShort(command.previousState(), 40),
                sanitizeShort(command.newState(), 40),
                sanitizeReason(command.reason()),
                sanitizeShort(command.relatedType(), 40),
                command.relatedId(),
                sanitizeShort(command.correlationId(), 64),
                command.occurredAt() != null ? command.occurredAt() : Instant.now()
        );
        return auditRepository.save(event);
    }

    @Transactional(readOnly = true)
    @PreAuthorize("hasRole('ADMIN')")
    public AuditPageDto search(
            String q,
            String actionType,
            String targetType,
            String actorIdRaw,
            String fromRaw,
            String toRaw,
            int page,
            int size) {
        if (page < 0 || page > 1_000_000 || size < 1 || size > 50) {
            throw new BadRequestException("Tham số phân trang nhật ký hệ thống không hợp lệ.");
        }
        QuerySpec spec = parseSpec(q, actionType, targetType, actorIdRaw, fromRaw, toRaw);
        var query = queryUnified(spec, null);
        long total = reader.count(query);
        var slice = reader.fetch(query, size, (long) page * size).stream().map(this::project).toList();
        long totalPages = total == 0 ? 0 : (total + size - 1) / size;
        return new AuditPageDto(slice, total, totalPages, page, size);
    }

    @Transactional(readOnly = true)
    @PreAuthorize("hasRole('ADMIN')")
    public AuditEventDto detail(String eventKey) {
        if (eventKey == null || eventKey.isBlank() || eventKey.length() > 40) {
            throw new BadRequestException("Mã sự kiện nhật ký không hợp lệ.");
        }
        String trimmed = eventKey.strip().toUpperCase(Locale.ROOT);
        QuerySpec allSpec = new QuerySpec(null, null, null, null, null, null);
        return reader.fetch(queryUnified(allSpec, trimmed), 1, 0).stream().map(this::project)
                .findFirst()
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy bản ghi nhật ký hệ thống."));
    }

    @Transactional(readOnly = true)
    @PreAuthorize("hasRole('ADMIN')")
    public byte[] exportCsv(
            String q,
            String actionType,
            String targetType,
            String actorIdRaw,
            String fromRaw,
            String toRaw) {
        QuerySpec spec = parseSpec(q, actionType, targetType, actorIdRaw, fromRaw, toRaw);
        var rows = reader.fetch(queryUnified(spec, null), MAX_EXPORT_ROWS, 0).stream().map(this::project).toList();
        StringBuilder csv = new StringBuilder();
        // UTF-8 BOM for Vietnamese compatibility in spreadsheet viewers
        csv.append('\uFEFF');
        csv.append("MaSuKien,ThoiGianUTC,NguonGhiNhan,MaQuanTriVien,TenQuanTriVien,LoaiHanhDong,LoaiDoiTuong,MaDoiTuong,TrangThaiTruoc,TrangThaiSau,LyDoGhiChu,MaThamChieu\r\n");
        for (AuditEventDto row : rows) {
            String actorName = row.actor() != null ? row.actor().displayName() : ("Admin #" + row.actorId());
            csv.append(csvCell(row.eventKey())).append(',')
                    .append(csvCell(row.occurredAt() != null ? row.occurredAt().toString() : "")).append(',')
                    .append(csvCell(row.eventSource())).append(',')
                    .append(csvCell(String.valueOf(row.actorId()))).append(',')
                    .append(csvCell(actorName)).append(',')
                    .append(csvCell(row.actionType())).append(',')
                    .append(csvCell(row.targetType())).append(',')
                    .append(csvCell(String.valueOf(row.targetId()))).append(',')
                    .append(csvCell(row.previousState())).append(',')
                    .append(csvCell(row.newState())).append(',')
                    .append(csvCell(row.reason())).append(',')
                    .append(csvCell(row.correlationId()))
                    .append("\r\n");
        }
        return csv.toString().getBytes(StandardCharsets.UTF_8);
    }

    public static String csvCell(String raw) {
        if (raw == null || raw.isEmpty()) {
            return "\"\"";
        }
        String safe = raw.replace("\r\n", " ").replace('\n', ' ').replace('\r', ' ');
        char first = safe.isBlank() ? ' ' : safe.stripLeading().charAt(0);
        if (first == '=' || first == '+' || first == '-' || first == '@' || first == '\t') {
            safe = "'" + safe;
        }
        return "\"" + safe.replace("\"", "\"\"") + "\"";
    }

    public static String sanitizeReason(String raw) {
        if (raw == null) {
            return null;
        }
        String cleaned = raw.strip();
        if (cleaned.isEmpty()) {
            return null;
        }
        cleaned = BEARER_PATTERN.matcher(cleaned).replaceAll("Bearer [REDACTED]");
        cleaned = API_KEY_PATTERN.matcher(cleaned).replaceAll("[REDACTED]");
        cleaned = SECRET_VALUE.matcher(cleaned).replaceAll("$1=[REDACTED]");
        if (cleaned.length() > 1000) {
            cleaned = cleaned.substring(0, 1000);
        }
        return cleaned;
    }

    private static String sanitizeShort(String raw, int maxLen) {
        if (raw == null) {
            return null;
        }
        String cleaned = raw.strip();
        if (cleaned.isEmpty()) {
            return null;
        }
        return cleaned.length() > maxLen ? cleaned.substring(0, maxLen) : cleaned;
    }

    private QuerySpec parseSpec(
            String q,
            String actionType,
            String targetType,
            String actorIdRaw,
            String fromRaw,
            String toRaw) {
        String cleanQ = q == null || q.isBlank() ? null : q.strip().toLowerCase(Locale.ROOT);
        if (cleanQ != null && cleanQ.length() > 120) {
            throw new BadRequestException("Từ khóa tìm kiếm nhật ký quá dài.");
        }
        String cleanAction = normalizeChoice(actionType, ALLOWED_ACTIONS, "Loại hành động không hợp lệ.");
        String cleanTarget = normalizeChoice(targetType, ALLOWED_TARGETS, "Loại đối tượng không hợp lệ.");
        Long actorId = null;
        if (actorIdRaw != null && !actorIdRaw.isBlank()) {
            try {
                actorId = Long.parseLong(actorIdRaw.strip());
                if (actorId < 1) {
                    throw new NumberFormatException();
                }
            } catch (NumberFormatException ex) {
                throw new BadRequestException("Mã người thực hiện không hợp lệ.");
            }
        }
        Instant fromTime = parseInstant(fromRaw);
        Instant toTime = parseInstant(toRaw);
        if (fromTime != null && toTime != null && !fromTime.isBefore(toTime)) {
            throw new BadRequestException("Khoảng thời gian lọc nhật ký không hợp lệ.");
        }
        return new QuerySpec(cleanQ, cleanAction, cleanTarget, actorId, fromTime, toTime);
    }

    private static String normalizeChoice(String value, Set<String> allowed, String errorMsg) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String upper = value.strip().toUpperCase(Locale.ROOT);
        if (!allowed.contains(upper)) {
            throw new BadRequestException(errorMsg);
        }
        return upper;
    }

    private static Instant parseInstant(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return OffsetDateTime.parse(value.strip()).toInstant();
        } catch (DateTimeException ex) {
            throw new BadRequestException("Định dạng thời gian ISO-8601 không hợp lệ.");
        }
    }

    private AuditReadRepository.Query queryUnified(QuerySpec spec, String key) {
        return reader.query(spec, key, enforcementRepository.ready(),
                "READY".equals(moderationHistory.readiness()) && moderationRequests.available());
    }

    private AuditEventDto project(AuditReadRepository.Row row) {
        return new AuditEventDto(row.eventKey(), row.auditId(), row.eventSource(), row.actorId(),
                row.actor(), row.actionType(), row.targetType(), row.targetId(), row.previousState(),
                row.newState(), sanitizeReason(row.reason()), row.relatedType(), row.relatedId(),
                row.correlationId(), row.occurredAt());
    }
}
