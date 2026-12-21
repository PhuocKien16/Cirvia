package vn.cirvia.moderation.controller;

import jakarta.validation.Valid;
import org.springframework.dao.DataAccessException;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.moderation.service.ModerationRetryService;

@RestController
@RequestMapping("/api/v1/admin/moderation/jobs/{id}")
@PreAuthorize("hasRole('ADMIN')")
public class ModerationRetryController {
    private final ModerationRetryService service;
    public ModerationRetryController(ModerationRetryService service){this.service=service;}
    @PostMapping("/retry") public ResponseEntity<ModerationRetryService.Receipt> retry(@PathVariable String id,@AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody ModerationRetryService.Request request){return ResponseEntity.accepted().body(service.retry(id,principal==null?null:principal.getId(),request));}
    @GetMapping("/requests") public ModerationRetryService.AuditPage requests(@PathVariable String id,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="10") int size){return service.list(id,page,size);}
    @ExceptionHandler(ModerationRetryService.RetryFailure.class) public ResponseEntity<ErrorResponse> failure(ModerationRetryService.RetryFailure failure){return ResponseEntity.status(failure.status()).body(new ErrorResponse(failure.code(),failure.getMessage()));}
    @ExceptionHandler(DataAccessException.class) public ResponseEntity<ErrorResponse> storage(DataAccessException ignored){return ResponseEntity.status(503).body(new ErrorResponse("REANALYSIS_WRITE_UNAVAILABLE","Audit và yêu cầu phân tích lại chưa được xác nhận. Gửi lại đúng UUID sau khi kết nối DB phục hồi."));}
    @ExceptionHandler({HttpMessageNotReadableException.class,MethodArgumentNotValidException.class}) public ResponseEntity<ErrorResponse> invalid(Exception ignored){return ResponseEntity.badRequest().body(new ErrorResponse("INVALID_REANALYSIS_REQUEST","UUID, phiên bản công việc hoặc lý do chưa hợp lệ."));}
}
