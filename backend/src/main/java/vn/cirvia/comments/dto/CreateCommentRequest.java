package vn.cirvia.comments.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public class CreateCommentRequest {

    @NotBlank(message = "Nội dung bình luận không được để trống")
    @Size(min = 1, max = 1000, message = "Bình luận phải từ 1 đến 1.000 ký tự")
    private String text;

    private Long parentCommentId;

    public CreateCommentRequest() {
    }

    public CreateCommentRequest(String text, Long parentCommentId) {
        this.text = text;
        this.parentCommentId = parentCommentId;
    }

    public String getText() {
        return text;
    }

    public void setText(String text) {
        this.text = text;
    }

    public Long getParentCommentId() {
        return parentCommentId;
    }

    public void setParentCommentId(Long parentCommentId) {
        this.parentCommentId = parentCommentId;
    }
}

