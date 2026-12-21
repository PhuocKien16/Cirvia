package vn.cirvia.enforcement.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.enforcement.repository.EnforcementRepository;
import vn.cirvia.enforcement.policy.EnforcementPolicy.TargetType;
import vn.cirvia.common.exception.ConflictException;

/** Called with the source lock held. Legacy DELETE cannot bypass an active moderation hold. */
@Service public class EnforcementDeletionGuard {
 private final EnforcementRepository repository;
 public EnforcementDeletionGuard(EnforcementRepository repository){this.repository=repository;}
 @Transactional(propagation=Propagation.MANDATORY) public void requireLegacyDelete(TargetType type,long target){
  if(!repository.hasCaseTable())return;
  var row=repository.find(type,target,true).orElse(null);
  if(row!=null&&(row.activeHideId()!=null||row.deletionState().equals("REQUESTED")))throw new ConflictException("Nội dung đang có quyết định kiểm duyệt. Hãy xử lý qua quy trình kiểm duyệt/khiếu nại; API xóa thông thường không thể bỏ qua thời hạn chờ.");
 }
}
