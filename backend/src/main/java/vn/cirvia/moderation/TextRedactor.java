package vn.cirvia.moderation;

import java.util.regex.Pattern;

/** Minimizes recognizable PII/credentials in text; never receives user/profile/session metadata. */
public final class TextRedactor {
    public static final String VERSION = "text-minimization-v1";
    private static final Pattern CREDENTIAL = Pattern.compile(
            "(?iu)(?:password|passwd|api[_-]?key|access[_-]?token|refresh[_-]?token|mật\\s*khẩu|mat\\s*khau)\\s*[:=]\\s*\\S+");
    private static final Pattern BEARER = Pattern.compile("(?i)\\bBearer\\s+[A-Za-z0-9._~+/-]+=*");
    private static final Pattern KEY = Pattern.compile("\\bsk-[A-Za-z0-9_-]{8,}\\b");
    private static final Pattern JWT = Pattern.compile("\\beyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\b");
    private static final Pattern EMAIL = Pattern.compile("(?i)[A-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Z0-9.-]+\\.[A-Z]{2,}");
    private static final Pattern PHONE = Pattern.compile("(?<!\\d)(?:\\+?84|0)[ .-]?(?:\\d[ .-]?){8,10}(?!\\d)|\\+\\d(?:[ ().-]*\\d){7,14}");
    public String redact(String text) {
        String result = CREDENTIAL.matcher(text).replaceAll("[CREDENTIAL]");
        result = BEARER.matcher(result).replaceAll("[CREDENTIAL]");
        result = KEY.matcher(result).replaceAll("[CREDENTIAL]");
        result = JWT.matcher(result).replaceAll("[CREDENTIAL]");
        result = EMAIL.matcher(result).replaceAll("[EMAIL]");
        return PHONE.matcher(result).replaceAll("[PHONE]");
    }
}
