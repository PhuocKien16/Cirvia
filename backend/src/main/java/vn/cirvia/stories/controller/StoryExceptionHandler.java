package vn.cirvia.stories.controller;

import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.chat.service.ChatFailure;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.exception.*;
import vn.cirvia.stories.service.StoryFailure;

@Order(Ordered.HIGHEST_PRECEDENCE)
@RestControllerAdvice(assignableTypes=StoryController.class)
public class StoryExceptionHandler {
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ErrorResponse> handle(Exception error) {
        int status=500; String code="STORY_ERROR",message="Không thể xử lý tin lúc này.";
        if (error instanceof StoryFailure failure) { status=failure.status(); code=failure.code(); message=failure.getMessage(); }
        else if (error instanceof ChatFailure failure) { status=failure.status(); code=failure.code(); message=failure.getMessage(); }
        else if (error instanceof ResourceNotFoundException || error instanceof ForbiddenException) { status=404; code="STORY_UNAVAILABLE"; message="Tin đã hết hạn hoặc không còn khả dụng"; }
        else if (error instanceof ConflictException || error instanceof DataIntegrityViolationException) { status=409; code="CONFLICT"; message="Yêu cầu xung đột; vui lòng kiểm tra mã gửi lại."; }
        else if (error instanceof org.springframework.web.HttpMediaTypeNotSupportedException) { status=415; code="UNSUPPORTED_MEDIA"; message="Định dạng yêu cầu không được hỗ trợ."; }
        else if (error instanceof org.springframework.web.HttpRequestMethodNotSupportedException) { status=405; code="METHOD_NOT_ALLOWED"; message="Phương thức không được hỗ trợ."; }
        else if (error instanceof BadRequestException || error instanceof org.springframework.web.bind.MethodArgumentNotValidException
                || error instanceof org.springframework.http.converter.HttpMessageNotReadableException
                || error instanceof org.springframework.web.method.annotation.MethodArgumentTypeMismatchException
                || error instanceof org.springframework.web.bind.ServletRequestBindingException) {
            status=400; code="BAD_REQUEST"; message="Yêu cầu tin không hợp lệ hoặc vượt giới hạn cho phép.";
        }
        return ResponseEntity.status(status).header("Cache-Control","private, no-store").body(new ErrorResponse(code,message));
    }
}
