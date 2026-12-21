package vn.cirvia.posts.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public class CreatePostRequest {

    @NotBlank(message = "Nội dung bài viết không được để trống")
    @Size(min = 1, max = 3000, message = "Bài viết phải từ 1 đến 3.000 ký tự")
    private String text;

    private String imageUrl;

    @Size(max = 5, message = "Mỗi bài viết tối đa 5 ảnh.")
    private java.util.List<String> imageUrls;

    public java.util.List<String> getImageUrls() { return imageUrls; }
    public void setImageUrls(java.util.List<String> value) { imageUrls = value; }

    private String locationName;

    public CreatePostRequest() {
    }

    public CreatePostRequest(String text, String imageUrl, String locationName) {
        this.text = text;
        this.imageUrl = imageUrl;
        this.locationName = locationName;
    }

    public String getText() {
        return text;
    }

    public void setText(String text) {
        this.text = text;
    }

    public String getImageUrl() {
        return imageUrl;
    }

    public void setImageUrl(String imageUrl) {
        this.imageUrl = imageUrl;
    }

    public String getLocationName() {
        return locationName;
    }

    public void setLocationName(String locationName) {
        this.locationName = locationName;
    }
}

