package vn.cirvia.chat.controller;

import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.chat.service.ChatFailure;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.exception.*;

/** Scoped handler: neither raw SQL/native errors nor private body/token/path enter logs or responses. */
@Order(Ordered.HIGHEST_PRECEDENCE)
@RestControllerAdvice(assignableTypes=ChatController.class)
public class ChatExceptionHandler {
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ErrorResponse> handle(Exception error) {
        int status=500; String code="CHAT_ERROR",message="Không thể xử lý yêu cầu Chat lúc này.";
        if (error instanceof ChatFailure failure) { status=failure.status(); code=failure.code(); message=failure.getMessage(); }
        else if (error instanceof ResourceNotFoundException) { status=404; code="NOT_FOUND"; message="Không tìm thấy cuộc trò chuyện hoặc media."; }
        else if (error instanceof ForbiddenException) { status=403; code="FORBIDDEN"; message="Không được phép gửi tin hoặc upload media với tài khoản này."; }
        else if (error instanceof ConflictException || error instanceof DataIntegrityViolationException) { status=409; code="CONFLICT"; message="Yêu cầu xung đột; hãy kiểm tra trạng thái hoặc mã gửi lại."; }
        else if (error instanceof org.springframework.web.HttpMediaTypeNotSupportedException) { status=415; code="UNSUPPORTED_MEDIA"; message="Định dạng yêu cầu không được hỗ trợ."; }
        else if (error instanceof org.springframework.web.HttpRequestMethodNotSupportedException) { status=405; code="METHOD_NOT_ALLOWED"; message="Phương thức không được hỗ trợ."; }
        else if (error instanceof BadRequestException || error instanceof org.springframework.web.bind.MethodArgumentNotValidException
                || error instanceof org.springframework.http.converter.HttpMessageNotReadableException
                || error instanceof org.springframework.web.method.annotation.MethodArgumentTypeMismatchException
                || error instanceof org.springframework.web.bind.ServletRequestBindingException) {
            status=400; code="BAD_REQUEST"; message="Yêu cầu Chat không hợp lệ hoặc vượt giới hạn cho phép.";
        }
        return ResponseEntity.status(status).header("Cache-Control","private, no-store").body(new ErrorResponse(code,message));
    }
}
