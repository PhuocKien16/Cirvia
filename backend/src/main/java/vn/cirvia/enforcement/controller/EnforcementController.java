package vn.cirvia.enforcement.controller;
import jakarta.validation.Valid;
import jakarta.servlet.http.HttpServletResponse;
import java.util.Map;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.enforcement.EnforcementModels.*;
import vn.cirvia.enforcement.policy.EnforcementPolicy.TargetType;
import vn.cirvia.enforcement.service.EnforcementService;
@RestController @RequestMapping("/api/v1") public class EnforcementController {
    private final EnforcementService service;
    public EnforcementController(EnforcementService service){this.service=service;}
    @ModelAttribute public void privateResponse(HttpServletResponse response){response.setHeader("Cache-Control","private, no-store");}
    @GetMapping("/admin/enforcement/status") @PreAuthorize("hasRole('ADMIN')") public Map<String,Object> status(){return Map.of("ready",service.ready(),"observeOnlyAi",true,"permanentDeleteEnabled",false,"minimumDeleteDays",30);}
    @GetMapping("/admin/posts/{id}/enforcement") @PreAuthorize("hasRole('ADMIN')") public CaseDto postCase(@PathVariable String id){return service.current(TargetType.POST,EnforcementService.id(id),null);}
    @PostMapping("/admin/posts/{id}/enforcement") @PreAuthorize("hasRole('ADMIN')") public Receipt post(@PathVariable String id,@Valid @RequestBody Command command,@AuthenticationPrincipal UserPrincipal principal){return service.enforce(principal.getId(),TargetType.POST,EnforcementService.id(id),null,command);}
    @GetMapping("/admin/posts/{id}/enforcement/history") @PreAuthorize("hasRole('ADMIN')") public Page<AdminDecision> postHistory(@PathVariable String id,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size){return service.history(TargetType.POST,EnforcementService.id(id),null,page,size);}
    @GetMapping("/admin/posts/{postId}/comments/{id}/enforcement") @PreAuthorize("hasRole('ADMIN')") public CaseDto commentCase(@PathVariable String postId,@PathVariable String id){return service.current(TargetType.COMMENT,EnforcementService.id(id),EnforcementService.id(postId));}
    @PostMapping("/admin/posts/{postId}/comments/{id}/enforcement") @PreAuthorize("hasRole('ADMIN')") public Receipt comment(@PathVariable String postId,@PathVariable String id,@Valid @RequestBody Command command,@AuthenticationPrincipal UserPrincipal principal){return service.enforce(principal.getId(),TargetType.COMMENT,EnforcementService.id(id),EnforcementService.id(postId),command);}
    @GetMapping("/admin/posts/{postId}/comments/{id}/enforcement/history") @PreAuthorize("hasRole('ADMIN')") public Page<AdminDecision> commentHistory(@PathVariable String postId,@PathVariable String id,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size){return service.history(TargetType.COMMENT,EnforcementService.id(id),EnforcementService.id(postId),page,size);}
    @GetMapping("/me/enforcement-decisions") public Page<OwnerDecision> owned(@AuthenticationPrincipal UserPrincipal principal,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size){return service.ownerDecisions(principal.getId(),page,size);}
    @GetMapping("/me/enforcement-decisions/{id}") public OwnerDecision own(@PathVariable String id,@AuthenticationPrincipal UserPrincipal principal){return service.ownerDecision(principal.getId(),EnforcementService.id(id));}
}
