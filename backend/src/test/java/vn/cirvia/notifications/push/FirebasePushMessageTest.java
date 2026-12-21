package vn.cirvia.notifications.push;

import com.google.api.client.json.gson.GsonFactory;
import com.google.gson.JsonParser;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import static org.junit.jupiter.api.Assertions.*;

/** Constructs the real Admin SDK payload; no Firebase call or credential lookup. */
class FirebasePushMessageTest {
    @org.junit.jupiter.api.Test
    void sqlTimeNeverRoundsAQueuedDeliveryIntoTheFuture() {
        var now = java.time.Instant.parse("2026-11-21T00:00:00.123456789Z");
        assertEquals("2026-11-21 00:00:00.123456", PushRepository.ts(now));
        // Text binding preserves all six digits even with MariaDB's compatibility prefix.
        assertFalse(java.time.LocalDateTime.parse(PushRepository.ts(now).replace(' ', 'T'))
                .toInstant(java.time.ZoneOffset.UTC).isAfter(now));
    }
    @ParameterizedTest
    @ValueSource(strings = {"FRIEND", "POST_REACTION", "CHAT", "CONTENT"})
    void backgroundNotificationUsesExplicitChannelAndPrivateGenericPreview(String kind) throws Exception {
        var payload = JsonParser.parseString(GsonFactory.getDefaultInstance().toString(
                FirebasePushGateway.message("MOCK_ONLY_TOKEN", 42, kind, 7))).getAsJsonObject();
        var android = payload.getAsJsonObject("android");
        var notification = android.getAsJsonObject("notification");
        assertEquals("high", android.get("priority").getAsString());
        assertEquals("cirvia_activity", notification.get("channel_id").getAsString());
        assertEquals("cirvia-42", notification.get("tag").getAsString());
        assertEquals("default", notification.get("sound").getAsString());
        assertEquals("private", notification.get("visibility").getAsString());
        assertEquals(4, payload.getAsJsonObject("data").size());
        assertEquals(PushAccessService.preview(kind), payload.getAsJsonObject("notification").get("body").getAsString());
        assertFalse(payload.toString().contains("reason"));
        assertFalse(payload.toString().contains("mediaUrl"));
    }
}
