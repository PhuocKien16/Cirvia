package vn.cirvia.notifications.push;
import jakarta.validation.Valid;
import jakarta.servlet.http.HttpServletResponse;
import java.util.Map;
import org.springframework.web.bind.annotation.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.enforcement.EnforcementModels.Page;
import vn.cirvia.enforcement.service.EnforcementService;
import vn.cirvia.notifications.push.PushModels.*;
@RestController @RequestMapping("/api/v1") public class PushController {
 private final PushDeviceService devices;private final PushAccessService access;private final PushInboxService inbox;
 public PushController(PushDeviceService devices,PushAccessService access,PushInboxService inbox){this.devices=devices;this.access=access;this.inbox=inbox;}
 @ModelAttribute public void headers(HttpServletResponse response){response.setHeader("Cache-Control","private, no-store");}
 @GetMapping("/push/status") public Map<String,Boolean> status(){return devices.status();}
 @PutMapping("/push/devices/{installation}") @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT) public void register(@RequestHeader("Authorization") String bearer,@PathVariable String installation,@Valid @RequestBody Registration body){devices.register(bearer,installation,body);}
 @DeleteMapping("/push/devices/{installation}") @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT) public void revoke(@RequestHeader("Authorization") String bearer,@PathVariable String installation){devices.revoke(bearer,installation);}
 @GetMapping("/push/events/{id}") public Route resolve(@AuthenticationPrincipal UserPrincipal user,@PathVariable String id){devices.ready();return access.resolve(user.getId(),EnforcementService.id(id));}
 @GetMapping("/notifications/activity") public Page<ActivityNotice> inbox(@AuthenticationPrincipal UserPrincipal user,@RequestParam(defaultValue="0")int page,@RequestParam(defaultValue="20")int size){return inbox.list(user.getId(),page,size);}
 @GetMapping("/notifications/activity/unread-count") public Map<String,Long> count(@AuthenticationPrincipal UserPrincipal user){return Map.of("unreadCount",inbox.unread(user.getId()));}
 @PostMapping("/notifications/activity/{id}/read") @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT) public void read(@AuthenticationPrincipal UserPrincipal user,@PathVariable String id){inbox.read(user.getId(),EnforcementService.id(id));}
}
