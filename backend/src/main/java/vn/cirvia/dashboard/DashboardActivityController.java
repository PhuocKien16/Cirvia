package vn.cirvia.dashboard;

import jakarta.servlet.http.HttpServletResponse;
import org.springframework.util.MultiValueMap;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.exception.BadRequestException;

@RestController
@RequestMapping("/api/v1/admin/dashboard/activity")
public class DashboardActivityController {
    private final DashboardActivityService service;
    public DashboardActivityController(DashboardActivityService service) { this.service=service; }
    @GetMapping public DashboardActivity.Response activity(@RequestParam MultiValueMap<String,String> params, HttpServletResponse response) {
        response.setHeader("Cache-Control","private, no-store");
        if (!params.keySet().stream().allMatch(k -> k.equals("mode")||k.equals("period")) || params.values().stream().anyMatch(values -> values.size()!=1))
            throw new BadRequestException("Bộ lọc biểu đồ chỉ hỗ trợ mode và period.");
        return service.activity(params.getFirst("mode"),params.getFirst("period"));
    }
}
