package vn.cirvia.likes;

import java.nio.file.*;
import java.util.*;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.yaml.snakeyaml.Yaml;
import static org.junit.jupiter.api.Assertions.*;

class ReactionContractTest {
    Path root() {
        Path root=Path.of("").toAbsolutePath();
        while(root!=null&&!Files.exists(root.resolve("project/contracts/openapi.yaml")))root=root.getParent();
        assertNotNull(root);return root;
    }
    @Test void activeContractResolvesAndContainsExactlySevenCanonicalTypes()throws Exception {
        var root=root();var api=new ObjectMapper().readTree(root.resolve("project/contracts/reactions.openapi.json").toFile());
        Map<String,Object> document=new Yaml().load(Files.readString(root.resolve("project/contracts/openapi.yaml")));
        var paths=(Map<?,?>)document.get("paths");int operations=0;
        for(var route:api.path("paths").properties()){
            var reference=(Map<?,?>)paths.get(route.getKey());assertNotNull(reference);
            assertEquals(route.getValue(),api.at(reference.get("$ref").toString().split("#",2)[1]));operations+=route.getValue().size();
        }
        assertEquals(8,operations);
        var types=api.at("/components/schemas/SetReactionRequest/properties/type/enum");
        assertEquals(Arrays.stream(ReactionType.values()).map(Enum::name).toList(),new ObjectMapper().convertValue(types,List.class));
    }
    @Test void v15UsesTheExactApprovedDdlWithoutReplacingOldLikes()throws Exception {
        var root=root();String approved=Files.readString(root.resolve("project/docs/decisions/0039-t31-reactions-proposal.sql"));
        assertEquals(approved,Files.readString(root.resolve("backend/src/main/resources/db/migration/V15__post_comment_reactions.sql")));
        assertTrue(approved.contains("ALTER TABLE post_likes"));assertTrue(approved.contains("PRIMARY KEY (user_id, comment_id)"));
    }
}
