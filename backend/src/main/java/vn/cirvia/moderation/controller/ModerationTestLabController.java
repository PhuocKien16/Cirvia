package vn.cirvia.moderation.controller;

import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.moderation.service.ModerationTestLabService;

@RestController
@RequestMapping("/api/v1/admin/moderation/test-lab")
@PreAuthorize("hasRole('ADMIN')")
public class ModerationTestLabController {
    private final ModerationTestLabService service;
    public ModerationTestLabController(ModerationTestLabService service){this.service=service;}
    @PostMapping public ModerationTestLabService.Response analyze(@AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody ModerationTestLabService.Request request) {
        return service.analyze(principal==null?null:principal.getId(),request);
    }
    @ExceptionHandler(ModerationTestLabService.LabFailure.class)
    public ResponseEntity<ErrorResponse> unavailable(ModerationTestLabService.LabFailure failure) {
        return ResponseEntity.status(failure.status()).body(new ErrorResponse(failure.code(),failure.getMessage()));
    }
    @ExceptionHandler({HttpMessageNotReadableException.class,MethodArgumentNotValidException.class})
    public ResponseEntity<ErrorResponse> invalid(Exception ignored) {
        return ResponseEntity.badRequest().body(new ErrorResponse("INVALID_TEST_LAB_REQUEST","Chỉ nhập văn bản tổng hợp tối đa 3000 đơn vị UTF-16, xác nhận dữ liệu thử nghiệm và mã UUID hợp lệ."));
    }
}
