package vn.cirvia.stories.service;

public final class StoryFailure extends RuntimeException {
    private final int status;
    private final String code;
    public StoryFailure(int status,String code,String message) { super(message); this.status=status; this.code=code; }
    public int status() { return status; }
    public String code() { return code; }
    public static StoryFailure missing() { return new StoryFailure(404,"STORY_UNAVAILABLE","Tin đã hết hạn hoặc không còn khả dụng"); }
    public static StoryFailure quota() { return new StoryFailure(429,"STORY_QUOTA","Bạn đã đạt giới hạn tin. Vui lòng thử lại sau."); }
}
