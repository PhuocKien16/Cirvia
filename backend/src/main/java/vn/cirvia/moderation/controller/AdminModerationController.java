package vn.cirvia.moderation.controller;

import java.util.Map;
import org.springframework.http.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.dao.DataAccessException;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.moderation.service.AdminModerationService;

@RestController
@RequestMapping("/api/v1/admin/moderation")
@PreAuthorize("hasRole('ADMIN')")
public class AdminModerationController {
    private final AdminModerationService service;
    public AdminModerationController(AdminModerationService service) { this.service=service; }
    @GetMapping("/status") public AdminModerationService.Status status() { return service.status(); }
    @GetMapping("/jobs") public vn.cirvia.moderation.repository.ModerationHistoryRepository.QueuePage queue(@RequestParam Map<String,String> query) { return service.queue(query); }
    @GetMapping("/analyses") public AdminModerationService.Page list(@RequestParam Map<String,String> query) { return service.list(AdminModerationService.filter(query)); }
    @GetMapping("/analyses/{id}") public AdminModerationService.Detail detail(@PathVariable String id) { return service.detail(id); }
    @GetMapping("/statistics") public AdminModerationService.Statistics statistics(@RequestParam Map<String,String> query) { return service.statistics(AdminModerationService.filter(query)); }
    @ExceptionHandler(AdminModerationService.StorageUnavailable.class)
    public ResponseEntity<ErrorResponse> storage(AdminModerationService.StorageUnavailable error) {
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(new ErrorResponse(error.code(),"Kho lịch sử AI chưa sẵn sàng. Vui lòng kiểm tra schema hoặc kết nối database."));
    }
    @ExceptionHandler({DataAccessException.class,IllegalStateException.class})
    public ResponseEntity<ErrorResponse> readFailure(RuntimeException ignored) {
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(new ErrorResponse("MODERATION_READ_FAILED","Chưa thể đọc lịch sử AI. Vui lòng thử lại."));
    }
}
