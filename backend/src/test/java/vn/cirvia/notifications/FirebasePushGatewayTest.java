package vn.cirvia.notifications;
import org.junit.jupiter.api.Test;
import vn.cirvia.notifications.push.*;
import static org.junit.jupiter.api.Assertions.*;
class FirebasePushGatewayTest {
 @Test void absentConfigurationStaysOfflineAndDoesNotBreakStartup(){
   var off=new FirebasePushGateway(false,"","");assertFalse(off.ready());assertEquals(PushGateway.Result.RETRY,off.send("MOCKED_NOT_REAL",1,"CHAT",1));off.close();
   var missing=new FirebasePushGateway(true,"","");assertFalse(missing.ready());missing.close();
   var invalidPath=new FirebasePushGateway(true,"fixture-project","\u0000");assertFalse(invalidPath.ready());invalidPath.close();
 }
 @Test void writeOnlyTokenDtoIsRedacted(){var token="MOCKED_REGISTRATION_TOKEN";assertFalse(new PushModels.Registration(token).toString().contains(token));}
 // No credential lookup or external network is used by these tests.
}
