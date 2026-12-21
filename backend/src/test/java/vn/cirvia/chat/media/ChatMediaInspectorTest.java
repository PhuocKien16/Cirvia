package vn.cirvia.chat.media;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.file.*;
import java.time.*;
import java.util.*;
import org.junit.jupiter.api.Test;
import vn.cirvia.chat.media.ChatMediaInspector.Metadata;
import vn.cirvia.chat.service.ChatFailure;
import vn.cirvia.chat.policy.ChatInput;
import static org.junit.jupiter.api.Assertions.*;

class ChatMediaInspectorTest {
    @Test void codePointLimitKeepsEmojiAndCombiningSequencesWithoutNormalizing() {
        String text="😀".repeat(2000);assertEquals(text,ChatInput.text(text,true));
        assertThrows(RuntimeException.class,()->ChatInput.text(text+"😀",true));
        assertEquals("e\u0301👩🏽‍💻",ChatInput.text("e\u0301👩🏽‍💻",true));
        assertThrows(RuntimeException.class,()->ChatInput.text("\uD83D",true));
        assertThrows(RuntimeException.class,()->ChatInput.text("\uDE00",true));
        assertThrows(RuntimeException.class,()->ChatInput.text("\u200d\uFE0F",true));
    }
    @Test void strictUuidCannotUseShortFormsAcceptedByJavaUuidParser() {
        assertThrows(RuntimeException.class,()->ChatInput.key("1-1-1-1-1"));
        String uuid=UUID.randomUUID().toString();assertEquals(uuid,ChatInput.key(uuid.toUpperCase(Locale.ROOT)));
    }
    @Test void videoAcceptsOnlyApprovedContainerCodecDurationDimensionsAndSize() {
        ChatMediaInspector.validateVideo(new Metadata("video/mp4",1024,1080,1920,120000L,90,"h264","aac"));
        for(var bad:List.of(new Metadata("video/mp4",1024,1921,1080,1000L,0,"h264",null),
                new Metadata("video/mp4",1024,640,480,120001L,0,"h264",null),
                new Metadata("video/mp4",1024,640,480,1000L,0,"hevc","aac"),
                new Metadata("video/mp4",1024,640,480,1000L,0,"h264","mp3"),
                new Metadata("video/mp4",1024,640,480,1000L,45,"h264",null),
                new Metadata("video/mp4",ChatMediaInspector.VIDEO_BYTES+1,640,480,1000L,0,"h264",null))) {
            assertEquals(415,assertThrows(ChatFailure.class,()->ChatMediaInspector.validateVideo(bad)).status());
        }
    }
    @Test void missingNativeToolsFailClosedWithoutExposingConfiguredPaths() {
        var inspector=new ChatMediaInspector(new ObjectMapper(),"","");
        var failure=assertThrows(ChatFailure.class,()->inspector.available("VIDEO"));assertEquals(503,failure.status());
        assertDoesNotThrow(()->inspector.available("IMAGE"));
    }
    @Test void nativeToolTimeoutKillsTheChildAndDoesNotWaitForItsFullSleep() {
        var inspector=new ChatMediaInspector(new ObjectMapper(),"","");
        String java=Path.of(System.getProperty("java.home"),"bin",System.getProperty("os.name").startsWith("Windows")?"java.exe":"java").toString();
        Instant start=Instant.now();
        var failure=assertThrows(ChatFailure.class,()->inspector.run(List.of(java,"-cp",System.getProperty("java.class.path"),Sleeper.class.getName()),1,64));
        assertEquals(503,failure.status());assertTrue(Duration.between(start,Instant.now()).toSeconds()<5);
    }
    public static class Sleeper { public static void main(String[] args)throws Exception { Thread.sleep(10000); } }
}
