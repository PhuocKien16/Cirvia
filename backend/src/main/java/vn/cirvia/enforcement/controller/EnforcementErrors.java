package vn.cirvia.enforcement.controller;
import org.springframework.dao.DataAccessException;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.enforcement.policy.EnforcementPolicy;
import vn.cirvia.enforcement.service.EnforcementService;
@RestControllerAdvice(basePackages={"vn.cirvia.enforcement.controller","vn.cirvia.appeals.controller","vn.cirvia.notifications.controller"})
@org.springframework.core.annotation.Order(org.springframework.core.Ordered.HIGHEST_PRECEDENCE)
public class EnforcementErrors {
    @ExceptionHandler(EnforcementService.NotReady.class) public ResponseEntity<ErrorResponse> notReady(Exception ignored){return ResponseEntity.status(503).body(new ErrorResponse("ENFORCEMENT_NOT_READY","Workflow kiểm duyệt chưa sẵn sàng. Vui lòng kiểm tra schema/kết nối database."));}
    @ExceptionHandler(DataAccessException.class) public ResponseEntity<ErrorResponse> storage(Exception ignored){return ResponseEntity.status(503).body(new ErrorResponse("ENFORCEMENT_STORAGE_UNAVAILABLE","Chưa xác nhận được thao tác. Giữ nguyên commandKey khi thử lại sau khi DB phục hồi."));}
    @ExceptionHandler(EnforcementPolicy.Rejected.class) public ResponseEntity<ErrorResponse> policy(EnforcementPolicy.Rejected failure){int code=failure.code()==EnforcementPolicy.RejectionCode.FORBIDDEN?403:failure.code()==EnforcementPolicy.RejectionCode.INVALID_INPUT?400:409;return ResponseEntity.status(code).body(new ErrorResponse(failure.code().name(),"Thao tác không phù hợp với quyền hoặc trạng thái hiện tại. Hãy tải lại nội dung xử lý."));}
}
