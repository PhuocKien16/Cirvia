package vn.cirvia.notifications.push;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.notifications.push.PushModels.Delivery;
@Service public class PushWorkStore {
 private final PushRepository repository;
 public PushWorkStore(PushRepository repository){this.repository=repository;}
 @Transactional(propagation=Propagation.REQUIRES_NEW) public void expand(long id){repository.expand(id);}
 @Transactional(propagation=Propagation.REQUIRES_NEW) public boolean claim(Delivery d){return repository.claim(d);}
 @Transactional(propagation=Propagation.REQUIRES_NEW) public void finish(Delivery d,String status,String code,boolean invalid){repository.finish(d,status,code);if(invalid)repository.invalidate(d.token(),d.generation());}
}
