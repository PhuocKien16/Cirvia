package vn.cirvia.notifications.controller;
import java.util.Map;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.enforcement.EnforcementModels.Page;
import vn.cirvia.enforcement.service.EnforcementService;
import vn.cirvia.notifications.service.ContentNotificationService;
@RestController @RequestMapping("/api/v1/notifications/content") public class ContentNotificationController {
    private final ContentNotificationService service;
    public ContentNotificationController(ContentNotificationService service){this.service=service;}
    @ModelAttribute public void privateResponse(HttpServletResponse response){response.setHeader("Cache-Control","private, no-store");}
    @GetMapping public Page<ContentNotificationService.Dto> list(@AuthenticationPrincipal UserPrincipal principal,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size){return service.inbox(principal.getId(),page,size);}
    @GetMapping("/unread-count") public Map<String,Long> count(@AuthenticationPrincipal UserPrincipal principal){return Map.of("unreadCount",service.unread(principal.getId()));}
    @PostMapping("/{id}/read") public ResponseEntity<Void> read(@AuthenticationPrincipal UserPrincipal principal,@PathVariable String id){service.mark(principal.getId(),EnforcementService.id(id));return ResponseEntity.noContent().build();}
}
