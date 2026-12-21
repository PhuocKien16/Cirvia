package vn.cirvia.appeals.service;
import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.appeals.AppealModels.Row;
import vn.cirvia.appeals.repository.AppealRepository;
@Service public class AppealStatusService {
    private final AppealRepository appeals;
    public AppealStatusService(AppealRepository appeals){this.appeals=appeals;}
    @Transactional(readOnly=true) public Optional<Row> forDecision(long id){return appeals.byDecision(id);}
    @Transactional(readOnly=true) public boolean pending(Long decision){return decision!=null&&appeals.byDecision(decision).filter(a->a.status().equals("SUBMITTED")).isPresent();}
}
