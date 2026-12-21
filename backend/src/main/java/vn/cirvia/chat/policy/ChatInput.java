package vn.cirvia.chat.policy;

import java.util.Locale;
import java.util.regex.Pattern;
import vn.cirvia.chat.dto.ChatDtos.SendRequest;
import vn.cirvia.common.exception.BadRequestException;

/** Validation keeps the exact valid Unicode input. Never trim, normalize or split an emoji. */
public final class ChatInput {
    private static final Pattern UUID = Pattern.compile("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}");
    private ChatInput() {}
    public static String key(String value) {
        if (value == null || !UUID.matcher(value).matches()) throw bad();
        return value.toLowerCase(Locale.ROOT);
    }
    public static String text(String value, boolean required) {
        if (value == null) { if (required) throw bad(); return null; }
        if (value.isEmpty() || value.codePointCount(0, value.length()) > 2000) throw bad();
        boolean visible = false;
        for (int i=0; i<value.length();) {
            char ch = value.charAt(i);
            if (Character.isSurrogate(ch) && (!Character.isHighSurrogate(ch) || i+1>=value.length()
                    || !Character.isLowSurrogate(value.charAt(i+1)))) throw bad();
            int cp = value.codePointAt(i); i += Character.charCount(cp);
            if (Character.isISOControl(cp) && cp!='\t' && cp!='\n' && cp!='\r') throw bad();
            if (!Character.isWhitespace(cp) && !Character.isSpaceChar(cp)
                    && Character.getType(cp)!=Character.FORMAT && Character.getType(cp)!=Character.NON_SPACING_MARK) visible=true;
        }
        if (!visible) throw bad();
        return value;
    }
    public static SendRequest message(SendRequest input) {
        if (input == null || input.type() == null) throw bad();
        if (input.type().equals("SHARED_POST")) {
            if (input.sharedPostId()==null || input.sharedPostId()<1 || input.body()!=null || input.attachmentId()!=null) throw bad();
            return new SendRequest(key(input.clientMessageId()),input.type(),null,null,input.sharedPostId());
        }
        if (input.type().equals("AUDIO")) {
            if (input.body()!=null || input.sharedPostId()!=null || input.attachmentId()==null || input.attachmentId()<1) throw bad();
            return new SendRequest(key(input.clientMessageId()),"AUDIO",null,input.attachmentId(),null);
        }
        boolean text = input.type().equals("TEXT");
        if (!text && !input.type().equals("IMAGE") && !input.type().equals("VIDEO")) throw bad();
        if (input.sharedPostId()!=null || (text ? input.attachmentId()!=null : input.attachmentId()==null || input.attachmentId()<1)) throw bad();
        return new SendRequest(key(input.clientMessageId()), input.type(), text(input.body(), text), input.attachmentId());
    }
    public static BadRequestException bad() { return new BadRequestException("Yêu cầu Chat không hợp lệ hoặc vượt giới hạn cho phép."); }
}
