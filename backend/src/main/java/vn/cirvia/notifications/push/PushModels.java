package vn.cirvia.notifications.push;
import com.fasterxml.jackson.annotation.JsonAnySetter;
import jakarta.validation.constraints.*;
import java.time.Instant;
import vn.cirvia.common.exception.BadRequestException;
public final class PushModels {
 private PushModels(){}
 public record Registration(@NotBlank @Size(min=20,max=4096) @Pattern(regexp="[A-Za-z0-9_:.\\-]+") String token){
  @JsonAnySetter public void unknown(String key,Object value){throw new BadRequestException("Trường đăng ký thiết bị không hợp lệ.");}
  @Override public String toString(){return "PushRegistration[redacted]";}
 }
 public record Device(long id,String installation,String hash,String token,long userId,String sessionHash,Instant expires,long generation,boolean enabled){@Override public String toString(){return "PushDevice[redacted]";}}
 public record Event(long id,String key,String kind,long recipient,Long actor,long source,Long post,Long comment,Long conversation,Instant at,Instant readAt){}
 public record Delivery(long id,long event,long token,long generation,int attempts){}
 public record Route(String kind,long referenceId,Long postId,Long commentId){}
 public record ActivityNotice(long id,String type,String message,long postId,Long commentId,Instant createdAt,Instant readAt){}
}
