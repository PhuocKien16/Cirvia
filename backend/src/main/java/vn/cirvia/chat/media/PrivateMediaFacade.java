package vn.cirvia.chat.media;

import java.io.InputStream;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

/** Shared private-media primitives. Each domain retains its own authorization and upload rows. */
@Service
public class PrivateMediaFacade {
    private final PrivateChatStorage storage;
    private final ChatMediaInspector inspector;
    public PrivateMediaFacade(PrivateChatStorage storage,ChatMediaInspector inspector) { this.storage=storage; this.inspector=inspector; }
    public void available(String type) { inspector.available(type); }
    public ChatMediaInspector.Metadata receiveStory(String key,InputStream input,long bytes,String sha,String type,String mime) {
        return inspector.inspectStory(storage.receive(key,input,bytes,sha),type,mime);
    }
    public void promote(String key) { storage.promote(key); }
    public boolean discard(String key) { return storage.discardGeneration(key); }
    public Resource resource(String key,long size) { return storage.resource(key,size); }
}
