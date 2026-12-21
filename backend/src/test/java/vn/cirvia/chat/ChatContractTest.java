package vn.cirvia.chat;

import com.fasterxml.jackson.databind.*;
import java.nio.file.*;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.yaml.snakeyaml.Yaml;
import static org.junit.jupiter.api.Assertions.*;

class ChatContractTest {
    @Test void approvedExternalContractResolvesFromTheExistingRootWithoutReplacingOtherPaths()throws Exception {
        Path root=Path.of("").toAbsolutePath();
        while(root!=null && !Files.exists(root.resolve("project/contracts/openapi.yaml")))root=root.getParent();
        assertNotNull(root);
        Map<String,Object> document=new Yaml().load(Files.readString(root.resolve("project/contracts/openapi.yaml")));
        var api=new ObjectMapper().readTree(root.resolve("project/contracts/chat.openapi.json").toFile());
        var paths=(Map<?,?>)document.get("paths");assertTrue(paths.containsKey("/api/v1/admin/moderation/analyses"));
        for(var entry:api.path("paths").properties()) {
            var reference=(Map<?,?>)paths.get(entry.getKey());assertNotNull(reference);
            String pointer=reference.get("$ref").toString().split("#",2)[1];assertEquals(entry.getValue(),api.at(pointer));
        }
        assertEquals(9,api.path("paths").size());assertTrue(api.path("components").path("schemas").has("ChatSendRequest"));
        var stories=new ObjectMapper().readTree(root.resolve("project/contracts/stories.openapi.json").toFile());
        for (var entry:stories.path("paths").properties()) {
            var reference=(Map<?,?>)paths.get(entry.getKey()); assertNotNull(reference);
            assertEquals(entry.getValue(),stories.at(reference.get("$ref").toString().split("#",2)[1]));
        }
        assertEquals(9,stories.path("paths").size());
        assertTrue(api.path("components").path("schemas").path("ChatMessage").path("properties").has("storyId"));
        assertFalse(api.path("components").path("schemas").path("ChatSendRequest").toString().contains("STORY_REPLY"));
    }
}
