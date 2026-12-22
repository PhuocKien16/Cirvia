package vn.cirvia.appeals.controller;
import jakarta.validation.Valid;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.appeals.AppealModels.*;
import vn.cirvia.appeals.service.AppealService;
import vn.cirvia.enforcement.EnforcementModels.Page;
import vn.cirvia.enforcement.service.EnforcementService;
@RestController @RequestMapping("/api/v1") public class AppealController {
    private final AppealService service;
    public AppealController(AppealService service){this.service=service;}
    @ModelAttribute public void privateResponse(HttpServletResponse response){response.setHeader("Cache-Control","private, no-store");}
    @PostMapping("/enforcement-decisions/{id}/appeals") public Dto submit(@PathVariable String id,@Valid @RequestBody Submit command,@AuthenticationPrincipal UserPrincipal principal){return service.submit(principal.getId(),EnforcementService.id(id),command);}
    @GetMapping("/me/appeals") public Page<Dto> owned(@AuthenticationPrincipal UserPrincipal principal,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size){return service.owned(principal.getId(),page,size);}
    @GetMapping("/me/appeals/{id}") public Dto own(@PathVariable String id,@AuthenticationPrincipal UserPrincipal principal){return service.owner(principal.getId(),EnforcementService.id(id));}
    @GetMapping("/admin/appeals") @PreAuthorize("hasRole('ADMIN')") public Page<AdminDto> list(
            @RequestParam(required=false) String status,
            @RequestParam(required=false) String targetType,
            @RequestParam(required=false) String q,
            @RequestParam(defaultValue="0") int page,
            @RequestParam(defaultValue="20") int size){
        return service.adminList(status,targetType,q,page,size);
    }
    @GetMapping("/admin/appeals/statistics") @PreAuthorize("hasRole('ADMIN')") public Statistics statistics(){return service.adminStatistics();}
    @GetMapping("/admin/appeals/{id}") @PreAuthorize("hasRole('ADMIN')") public AdminDto detail(@PathVariable String id){return service.admin(EnforcementService.id(id));}
    @PostMapping("/admin/appeals/{id}/review") @PreAuthorize("hasRole('ADMIN')") public AdminDto review(@PathVariable String id,@Valid @RequestBody Review command,@AuthenticationPrincipal UserPrincipal principal){return service.review(principal.getId(),EnforcementService.id(id),command);}
}
