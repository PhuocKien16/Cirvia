package vn.cirvia.reports.service;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.reports.repository.ReportRepository;
@Service public class ReportEnforcementContextService {
    private final ReportRepository reports;
    public ReportEnforcementContextService(ReportRepository reports){this.reports=reports;}
    @Transactional(propagation=Propagation.MANDATORY) public void requireTarget(Long id,String type,long target){
        if(id==null)return;var report=reports.findById(id).orElseThrow(()->new BadRequestException("Báo cáo không tồn tại."));
        Long actual=report.getTargetType().name().equals("POST")&&report.getPost()!=null?report.getPost().getId():report.getComment()!=null?report.getComment().getId():null;
        if(!report.getTargetType().name().equals(type)||actual==null||actual!=target)throw new BadRequestException("Báo cáo không thuộc nội dung này.");
    }
}
