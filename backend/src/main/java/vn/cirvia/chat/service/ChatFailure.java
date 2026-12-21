package vn.cirvia.chat.service;

/** Safe fixed messages only: never include user text, storage paths, SQL or native-tool output. */
public class ChatFailure extends RuntimeException {
    private final int status;
    private final String code;
    public ChatFailure(int status, String code, String message) { super(message); this.status=status; this.code=code; }
    public int status() { return status; }
    public String code() { return code; }
    public static ChatFailure unavailable() { return new ChatFailure(503,"CHAT_MEDIA_UNAVAILABLE","Kho media hoặc công cụ kiểm tra video chưa sẵn sàng."); }
}
