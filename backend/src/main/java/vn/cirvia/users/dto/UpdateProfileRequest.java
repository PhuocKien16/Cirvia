package vn.cirvia.users.dto;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public class UpdateProfileRequest {
    @NotBlank(message = "Tên hiển thị không được để trống")
    @Size(min = 1, max = 50, message = "Tên hiển thị phải từ 1 đến 50 ký tự")
    private String displayName;
    @Size(max = 300, message = "Tiểu sử không được vượt quá 300 ký tự")
    private String bio;
    @Size(max = 255, message = "Đường dẫn ảnh đại diện không hợp lệ")
    private String avatarId;
    private boolean bioProvided;
    private boolean avatarIdProvided;

    public UpdateProfileRequest() {}
    public UpdateProfileRequest(String displayName, String bio, String avatarId) {
        this.displayName = displayName;
        setBio(bio);
        setAvatarId(avatarId);
    }
    public String getDisplayName() { return displayName; }
    public void setDisplayName(String value) { displayName = value; }
    public String getBio() { return bio; }
    public void setBio(String value) { bio = value; bioProvided = true; }
    public String getAvatarId() { return avatarId; }
    public void setAvatarId(String value) { avatarId = value; avatarIdProvided = true; }
    @JsonIgnore
    public boolean isBioProvided() { return bioProvided; }
    @JsonIgnore
    public boolean isAvatarIdProvided() { return avatarIdProvided; }
}