package vn.cirvia.chat.media;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.*;
import org.junit.jupiter.api.Test;
import vn.cirvia.chat.dto.ChatDtos.SendRequest;
import vn.cirvia.chat.policy.ChatInput;
import vn.cirvia.chat.service.ChatFailure;
import static org.junit.jupiter.api.Assertions.*;

class ChatAudioPolicyTest {
    @Test void audioDeclarationsHaveAnIndependentTenMiBLimit() {
        assertDoesNotThrow(()->ChatMediaInspector.declaration("AUDIO","audio/mp4",10485760));
        assertEquals(413,assertThrows(ChatFailure.class,()->ChatMediaInspector.declaration("AUDIO","audio/mp4",10485761)).status());
        assertEquals(415,assertThrows(ChatFailure.class,()->ChatMediaInspector.declaration("AUDIO","audio/mpeg",1)).status());
    }
    @Test void audioMetadataHasActualDurationAndNoInventedDimensions() {
        var good=new ChatMediaInspector.Metadata("audio/mp4",1024,null,null,120000L,null,null,"aac");
        assertDoesNotThrow(()->ChatMediaInspector.validateAudio(good));
        for(var bad:List.of(new ChatMediaInspector.Metadata("audio/mp4",1024,1,null,100L,null,null,"aac"),
                new ChatMediaInspector.Metadata("audio/mp4",1024,null,null,120001L,null,null,"aac"),
                new ChatMediaInspector.Metadata("audio/mp4",1024,null,null,null,null,null,"aac"),
                new ChatMediaInspector.Metadata("audio/mp4",1024,null,null,100L,null,"h264","aac"),
                new ChatMediaInspector.Metadata("audio/mp4",1024,null,null,100L,null,null,"mp3"))) {
            assertEquals(415,assertThrows(ChatFailure.class,()->ChatMediaInspector.validateAudio(bad)).status());
        }
    }
    @Test void audioRequiresAttachmentButForbidsBodyAndPostReferences() {
        String id=UUID.randomUUID().toString();
        assertEquals("AUDIO",ChatInput.message(new SendRequest(id,"AUDIO",null,1L,null)).type());
        assertThrows(RuntimeException.class,()->ChatInput.message(new SendRequest(id,"AUDIO","",1L,null)));
        assertThrows(RuntimeException.class,()->ChatInput.message(new SendRequest(id,"AUDIO",null,null,null)));
        assertThrows(RuntimeException.class,()->ChatInput.message(new SendRequest(id,"AUDIO",null,1L,1L)));
    }
    @Test void audioFailsClosedWhenProbeOrDecoderUnavailable() {
        var inspector=new ChatMediaInspector(new ObjectMapper(),"","");
        assertEquals(503,assertThrows(ChatFailure.class,()->inspector.available("AUDIO")).status());
    }
}
