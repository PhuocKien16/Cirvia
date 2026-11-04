package vn.cirvia.common.dto;

import java.util.List;
import java.util.Map;

public class ErrorResponse {
    private String code;
    private String message;
    private List<Map<String, String>> fieldErrors;
    private String requestId;

    public ErrorResponse() {
    }

    public ErrorResponse(String code, String message) {
        this.code = code;
        this.message = message;
    }

    public ErrorResponse(String code, String message, List<Map<String, String>> fieldErrors, String requestId) {
        this.code = code;
        this.message = message;
        this.fieldErrors = fieldErrors;
        this.requestId = requestId;
    }

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public String getMessage() {
        return message;
    }

    public void setMessage(String message) {
        this.message = message;
    }

    public List<Map<String, String>> getFieldErrors() {
        return fieldErrors;
    }

    public void setFieldErrors(List<Map<String, String>> fieldErrors) {
        this.fieldErrors = fieldErrors;
    }

    public String getRequestId() {
        return requestId;
    }

    public void setRequestId(String requestId) {
        this.requestId = requestId;
    }
}

