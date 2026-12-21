package vn.cirvia.posts.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public class UpdatePostRequest {

    @NotBlank(message = "Nội dung bài viết không được để trống")
    @Size(min = 1, max = 3000, message = "Nội dung bài viết phải từ 1 đến 3000 ký tự")
    private String text;

    private String imageUrl;

    @Size(max = 5, message = "Mỗi bài viết tối đa 5 ảnh.")
    private java.util.List<String> imageUrls;

    public java.util.List<String> getImageUrls() { return imageUrls; }
    public void setImageUrls(java.util.List<String> value) { imageUrls = value; }

    private String locationName;

    /**
     * Nếu true, xóa ảnh hiện tại (đặt imageUrl = null).
     * Nếu false và imageUrl == null, giữ nguyên ảnh cũ.
     */
    private boolean removeImage = false;

    public UpdatePostRequest() {}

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

    public boolean isRemoveImage() {
        return removeImage;
    }

    public boolean getRemoveImage() {
        return removeImage;
    }

    public void setRemoveImage(boolean removeImage) {
        this.removeImage = removeImage;
    }
}

