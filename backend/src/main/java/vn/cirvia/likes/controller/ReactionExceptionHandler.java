package vn.cirvia.likes.controller;

import org.springframework.core.*;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.exception.*;

/** No raw SQL, target metadata or private body is included in reaction errors/logs. */
@Order(Ordered.HIGHEST_PRECEDENCE) @RestControllerAdvice(assignableTypes=ReactionController.class)
public class ReactionExceptionHandler {
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ErrorResponse> handle(Exception error) {
        int status=500;String code="REACTION_ERROR",message="Chưa thể cập nhật cảm xúc. Vui lòng thử lại.";
        if(error instanceof ResourceNotFoundException){status=404;code="NOT_FOUND";message="Nội dung không còn khả dụng.";}
        else if(error instanceof BadRequestException || error instanceof org.springframework.web.bind.MethodArgumentNotValidException
                || error instanceof org.springframework.http.converter.HttpMessageNotReadableException
                || error instanceof org.springframework.web.method.annotation.MethodArgumentTypeMismatchException){status=400;code="BAD_REQUEST";message="Yêu cầu cảm xúc không hợp lệ.";}
        else if(error instanceof org.springframework.dao.DataAccessException){status=409;code="CONFLICT";message="Chưa xác nhận cập nhật. Vui lòng tải lại cảm xúc và thử lại.";}
        return ResponseEntity.status(status).header("Cache-Control","private, no-store").body(new ErrorResponse(code,message));
    }
}
