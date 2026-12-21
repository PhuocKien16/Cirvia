package vn.cirvia.chat.media;

import com.fasterxml.jackson.databind.*;
import java.awt.image.BufferedImage;
import java.io.*;
import java.math.BigDecimal;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.*;
import javax.imageio.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import vn.cirvia.chat.service.ChatFailure;

/** Inspects actual private bytes, never an external URL, original filename or client metadata. */
@Component
public class ChatMediaInspector {
    public static final long IMAGE_BYTES=5L*1024*1024, VIDEO_BYTES=50L*1024*1024, AUDIO_BYTES=10L*1024*1024, IMAGE_PIXELS=20_000_000;
    private final ObjectMapper json;
    private final String probePath, decoderPath;
    private final Semaphore probeSlots=new Semaphore(2);
    public record Metadata(String mime, long bytes, Integer width, Integer height, Long durationMs,
                           Integer rotation, String videoCodec, String audioCodec) {}
    public ChatMediaInspector(ObjectMapper json, @Value("${app.chat.ffprobe-path:}") String probePath,
                              @Value("${app.chat.ffmpeg-path:}") String decoderPath) {
        this.json=json; this.probePath=probePath; this.decoderPath=decoderPath;
    }
    public void available(String type) {
        if ((type.equals("VIDEO") || type.equals("AUDIO")) && (!executable(probePath) || !executable(decoderPath))) throw ChatFailure.unavailable();
    }
    private boolean executable(String path) {
        return path!=null && !path.isBlank() && Files.isRegularFile(Path.of(path)) && Files.isExecutable(Path.of(path));
    }
    public static void declaration(String type, String mime, long size) {
        long max;
        if ("IMAGE".equals(type) && mime!=null && Set.of("image/jpeg","image/png","image/webp").contains(mime)) max=IMAGE_BYTES;
        else if ("VIDEO".equals(type) && "video/mp4".equals(mime)) max=VIDEO_BYTES;
        else if ("AUDIO".equals(type) && "audio/mp4".equals(mime)) max=AUDIO_BYTES;
        else throw unsupported();
        if (size<1) throw new ChatFailure(400,"BAD_REQUEST","Kích thước media phải lớn hơn 0.");
        if (size>max) throw new ChatFailure(413,"MEDIA_TOO_LARGE","Media vượt giới hạn cho phép.");
    }
    public Metadata inspect(Path path, String type, String expectedMime) {
        try {
            long bytes=Files.size(path);
            declaration(type,expectedMime,bytes);
            return switch(type) {
                case "IMAGE" -> image(path,expectedMime,bytes);
                case "AUDIO" -> audio(path,bytes);
                default -> video(path,bytes);
            };
        } catch (ChatFailure failure) { throw failure; }
        catch (IOException | RuntimeException failure) { throw unsupported(); }
    }
    private Metadata image(Path path, String expectedMime, long bytes) throws IOException {
        try (var input=ImageIO.createImageInputStream(path.toFile())) {
            if (input==null) throw unsupported();
            var readers=ImageIO.getImageReaders(input);
            if (!readers.hasNext()) throw unsupported();
            var reader=readers.next();
            try {
                reader.setInput(input,true,true);
                String mime=switch (reader.getFormatName().toLowerCase(Locale.ROOT)) {
                    case "jpg","jpeg" -> "image/jpeg"; case "png" -> "image/png"; case "webp" -> "image/webp";
                    default -> throw unsupported();
                };
                if (!mime.equals(expectedMime)) throw unsupported();
                int width=reader.getWidth(0),height=reader.getHeight(0);
                if (width<1 || height<1 || (long)width*height>IMAGE_PIXELS) throw unsupported();
                BufferedImage decoded=reader.read(0);
                if (decoded==null || decoded.getWidth()!=width || decoded.getHeight()!=height) throw unsupported();
                decoded.flush(); return new Metadata(mime,bytes,width,height,null,null,null,null);
            } finally { reader.dispose(); }
        }
    }
    private Metadata video(Path path, long bytes) throws IOException {
        return video(path,bytes,false);
    }
    /** Story shares the native validators but enforces its independently approved 15-second bound. */
    public Metadata inspectStory(Path path,String type,String mime) {
        if (!Set.of("IMAGE","VIDEO").contains(type)) throw unsupported();
        try {
            long bytes=Files.size(path); declaration(type,mime,bytes);
            if (type.equals("VIDEO") && bytes>10L*1024*1024) throw new ChatFailure(413,"MEDIA_TOO_LARGE","Media vượt giới hạn cho phép.");
            return type.equals("IMAGE")?image(path,mime,bytes):video(path,bytes,true);
        } catch (ChatFailure failure) { throw failure; }
        catch (IOException | RuntimeException failure) { throw unsupported(); }
    }
    private Metadata video(Path path, long bytes,boolean story) throws IOException {
        available("VIDEO");
        if (!probeSlots.tryAcquire()) throw ChatFailure.unavailable();
        try {
            byte[] header;
            try (var input=Files.newInputStream(path)) { header=input.readNBytes(12); }
            if (header.length!=12 || header[4]!='f' || header[5]!='t' || header[6]!='y' || header[7]!='p') throw unsupported();
            var output=run(List.of(probePath,"-v","error","-threads","2","-protocol_whitelist","file",
                    "-enable_drefs","0","-use_absolute_path","0","-show_format","-show_streams","-of","json",path.toString()),10,65536);
            var root=json.readTree(output); var format=root.path("format");
            String brand=format.path("tags").path("major_brand").asText().trim();
            if (!Set.of("isom","iso2","iso3","iso4","iso5","iso6","mp41","mp42","avc1","M4V").contains(brand)) throw unsupported();
            JsonNode video=null,audio=null;
            for (var stream:root.path("streams")) {
                switch (stream.path("codec_type").asText()) {
                    case "video" -> { if (video!=null) throw unsupported(); video=stream; }
                    case "audio" -> { if (audio!=null) throw unsupported(); audio=stream; }
                    default -> throw unsupported();
                }
            }
            if (video==null || !video.path("codec_name").asText().equals("h264")
                    || (audio!=null && !audio.path("codec_name").asText().equals("aac"))) throw unsupported();
            int width=video.path("width").asInt(),height=video.path("height").asInt();
            int rotation=0;
            for (var side:video.path("side_data_list")) {
                if (side.has("rotation")) {
                    double degrees=side.path("rotation").asDouble(Double.NaN);
                    if (!Double.isFinite(degrees) || degrees!=Math.rint(degrees) || degrees%90!=0) throw unsupported();
                    rotation=Math.floorMod((int)degrees,360);
                }
            }
            long duration=duration(format.path("duration"));
            if (video.has("duration")) duration=Math.max(duration,duration(video.path("duration")));
            if (audio!=null && audio.has("duration")) duration=Math.max(duration,duration(audio.path("duration")));
            Metadata metadata=new Metadata("video/mp4",bytes,width,height,duration,rotation,"h264",audio==null?null:"aac");
            validateVideo(metadata);
            if (story && duration>15_000) throw unsupported();
            // Decode all supported streams with bounded CPU/time; probe metadata alone is insufficient.
            var decoded=run(List.of(decoderPath,"-v","error","-xerror","-nostdin","-threads","2","-protocol_whitelist","file",
                    "-enable_drefs","0","-use_absolute_path","0","-i",path.toString(),"-threads","2","-t",story?"16":"121",
                    "-progress","pipe:1","-nostats","-f","null","-"),30,65536);
            if (story) {
                long decodedMicros=0;
                for (String line:new String(decoded,java.nio.charset.StandardCharsets.UTF_8).split("\\R")) {
                    if (line.startsWith("out_time_us=")) {
                        try { decodedMicros=Math.max(decodedMicros,Long.parseLong(line.substring(12).trim())); }
                        catch (NumberFormatException failure) { throw unsupported(); }
                    }
                }
                if (decodedMicros<1 || decodedMicros>15_000_000) throw unsupported();
                metadata=new Metadata(metadata.mime(),bytes,width,height,Math.max(duration,(decodedMicros+999)/1000),rotation,"h264",audio==null?null:"aac");
            }
            return metadata;
        } finally { probeSlots.release(); }
    }
    private Metadata audio(Path path, long bytes) throws IOException {
        available("AUDIO");
        if (!probeSlots.tryAcquire()) throw ChatFailure.unavailable();
        try {
            byte[] header;
            try (var input=Files.newInputStream(path)) { header=input.readNBytes(12); }
            if (header.length!=12 || header[4]!='f' || header[5]!='t' || header[6]!='y' || header[7]!='p') throw unsupported();
            var output=run(List.of(probePath,"-v","error","-threads","2","-protocol_whitelist","file",
                    "-enable_drefs","0","-use_absolute_path","0","-show_format","-show_streams","-of","json",path.toString()),10,65536);
            var root=json.readTree(output); var format=root.path("format"); var streams=root.path("streams");
            if (!Set.of("M4A","isom","iso2","iso3","iso4","iso5","iso6","mp41","mp42").contains(
                    format.path("tags").path("major_brand").asText().trim()) || !streams.isArray() || streams.size()!=1) throw unsupported();
            var stream=streams.get(0);
            int channels=stream.path("channels").asInt(),rate=stream.path("sample_rate").asInt();
            if (!"audio".equals(stream.path("codec_type").asText()) || !"aac".equals(stream.path("codec_name").asText())
                    || !"LC".equals(stream.path("profile").asText()) || channels<1 || channels>2 || rate<8000 || rate>48000) throw unsupported();
            long ms=duration(format.path("duration"));
            if (stream.has("duration")) ms=Math.max(ms,duration(stream.path("duration")));
            var metadata=new Metadata("audio/mp4",bytes,null,null,ms,null,null,"aac"); validateAudio(metadata);
            var decoded=run(List.of(decoderPath,"-v","error","-xerror","-nostdin","-threads","2","-protocol_whitelist","file",
                    "-enable_drefs","0","-use_absolute_path","0","-i",path.toString(),"-map","0:a:0","-threads","2",
                    "-t","121","-progress","pipe:1","-nostats","-f","null","-"),30,65536);
            long decodedMicros=0;
            for(String line:new String(decoded,java.nio.charset.StandardCharsets.UTF_8).split("\\R")) {
                if(line.startsWith("out_time_us=")) {
                    try { decodedMicros=Math.max(decodedMicros,Long.parseLong(line.substring(12).trim())); }
                    catch(NumberFormatException error) { throw unsupported(); }
                }
            }
            if(decodedMicros<1 || decodedMicros>120_000_000L)throw unsupported();
            metadata=new Metadata("audio/mp4",bytes,null,null,Math.max(ms,(decodedMicros+999)/1000),null,null,"aac");
            validateAudio(metadata);return metadata;
        } finally { probeSlots.release(); }
    }
    public static void validateAudio(Metadata data) {
        if (!"audio/mp4".equals(data.mime()) || data.bytes()<1 || data.bytes()>AUDIO_BYTES
                || data.durationMs()==null || data.durationMs()<1 || data.durationMs()>120_000
                || !"aac".equals(data.audioCodec()) || data.videoCodec()!=null || data.width()!=null
                || data.height()!=null || data.rotation()!=null) throw unsupported();
    }
    private static long duration(JsonNode value) {
        try { return new BigDecimal(value.asText()).multiply(BigDecimal.valueOf(1000)).setScale(0,java.math.RoundingMode.CEILING).longValueExact(); }
        catch (ArithmeticException | NumberFormatException failure) { throw unsupported(); }
    }
    public static void validateVideo(Metadata data) {
        if (!"video/mp4".equals(data.mime()) || !"h264".equals(data.videoCodec())
                || (data.audioCodec()!=null && !data.audioCodec().equals("aac")) || data.bytes()<1 || data.bytes()>VIDEO_BYTES
                || data.durationMs()==null || data.durationMs()<1 || data.durationMs()>120_000
                || data.width()==null || data.height()==null || data.width()<1 || data.height()<1 || Math.max(data.width(),data.height())>1920 || Math.min(data.width(),data.height())>1080
                || data.rotation()==null || !Set.of(0,90,180,270).contains(data.rotation())) throw unsupported();
    }
    byte[] run(List<String> command, int seconds, int maxOutput) throws IOException {
        Process process;
        try { process=new ProcessBuilder(command).redirectError(ProcessBuilder.Redirect.DISCARD).start(); }
        catch (IOException failure) { throw ChatFailure.unavailable(); }
        var pool=Executors.newSingleThreadExecutor(r -> { var t=new Thread(r,"chat-media-probe-output"); t.setDaemon(true); return t; });
        Future<byte[]> output=pool.submit(() -> {
            try (var input=process.getInputStream()) {
                byte[] value=input.readNBytes(maxOutput+1);
                if (value.length>maxOutput) { process.destroyForcibly(); throw unsupported(); }
                return value;
            }
        });
        try {
            if (!process.waitFor(seconds,TimeUnit.SECONDS)) throw ChatFailure.unavailable();
            if (process.exitValue()!=0) throw unsupported();
            return output.get(2,TimeUnit.SECONDS);
        } catch (InterruptedException failure) { Thread.currentThread().interrupt(); throw ChatFailure.unavailable(); }
        catch (TimeoutException failure) { throw ChatFailure.unavailable(); }
        catch (ExecutionException failure) { throw unsupported(); }
        finally { process.destroyForcibly(); output.cancel(true); pool.shutdownNow(); }
    }
    public static ChatFailure unsupported() { return new ChatFailure(415,"UNSUPPORTED_MEDIA","Định dạng hoặc nội dung tệp không được hỗ trợ."); }
}
