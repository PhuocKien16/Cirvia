package vn.cirvia.cirvia_mobile

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/** Private AAC capture only. No network, credentials, public paths or background service. */
class VoiceRecorderBridge(private val activity: FlutterActivity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "vn.cirvia/voice_recorder")
    private val directory = File(activity.cacheDir, "cirvia_voice").apply { mkdirs() }.canonicalFile
    private val handler = Handler(Looper.getMainLooper())
    private var recorder: MediaRecorder? = null
    private var currentFile: File? = null
    private var owner: String? = null
    private var lastClip: Map<String, Any>? = null
    private var pending: MethodChannel.Result? = null
    private var pendingOwner: String? = null
    private val requestCode = 31426
    private var foreground = true
    init {
        directory.listFiles()?.filter { it.isFile && it.name.endsWith(".m4a") &&
            System.currentTimeMillis() - it.lastModified() > 24 * 60 * 60 * 1000L }?.forEach { it.delete() }
        channel.setMethodCallHandler { call, result ->
            val lease = call.argument<String>("owner")
            if (lease == null || !lease.matches(Regex("[A-Za-z0-9_-]{1,64}"))) {
                result.error("INVALID_OWNER", "Không thể xử lý bản ghi.", null)
            } else try {
                when (call.method) {
                    "permission" -> permission(lease, result)
                    "start" -> result.success(start(lease))
                    "stop" -> result.success(complete(lease))
                    "cancel" -> { cancel(lease); result.success(null) }
                    "delete" -> { deleteOwned(lease, call.argument<String>("path")); result.success(null) }
                    "settings" -> {
                        activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:${activity.packageName}")))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("VOICE_UNAVAILABLE", "Không thể xử lý bản ghi. Vui lòng thử lại.", null)
            }
        }
    }
    private fun permission(lease: String, result: MethodChannel.Result) {
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            result.success("granted"); return
        }
        if (pending != null) { result.error("BUSY", "Đang chờ quyền micro.", null); return }
        val preferences = activity.getSharedPreferences("voice_permissions", 0)
        if (preferences.getBoolean("asked", false) &&
            !activity.shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO)) {
            result.success("permanentlyDenied"); return
        }
        pending = result; pendingOwner = lease
        preferences.edit().putBoolean("asked", true).apply()
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), requestCode)
    }
    fun permissionResult(code: Int, results: IntArray) {
        if (code != requestCode) return
        val reply = pending; pending = null; pendingOwner = null
        reply?.success(if (results.firstOrNull() == PackageManager.PERMISSION_GRANTED) "granted"
            else if (!activity.shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO)) "permanentlyDenied" else "denied")
    }
    @Suppress("DEPRECATION")
    private fun start(lease: String): String {
        check(recorder == null)
        check(foreground && !activity.isFinishing && !activity.isDestroyed)
        check(activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED)
        val file = File(directory, "$lease-${UUID.randomUUID()}.m4a")
        val next = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(activity) else MediaRecorder()
        try {
            next.setAudioSource(MediaRecorder.AudioSource.MIC)
            next.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            next.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            next.setAudioChannels(1); next.setAudioSamplingRate(44100); next.setAudioEncodingBitRate(96000)
            next.setOutputFile(file.absolutePath)
            // Headroom covers AAC padding and stop latency under the server's 120s bound.
            next.setMaxDuration(119000); next.setMaxFileSize(10L * 1024 * 1024)
            next.setOnInfoListener { source, what, _ ->
                if (what == MediaRecorder.MEDIA_RECORDER_INFO_MAX_DURATION_REACHED ||
                    what == MediaRecorder.MEDIA_RECORDER_INFO_MAX_FILESIZE_REACHED) handler.post {
                    if (recorder === source && owner == lease) {
                        try { channel.invokeMethod("completed", complete(lease)) }
                        catch (_: Exception) { cancel(lease); channel.invokeMethod("failed", mapOf("owner" to lease)) }
                    }
                }
            }
            next.setOnErrorListener { source, _, _ -> handler.post {
                if (recorder === source && owner == lease) {
                    cancel(lease); channel.invokeMethod("failed", mapOf("owner" to lease))
                }
            } }
            next.prepare(); next.start()
            owner = lease; currentFile = file; recorder = next; lastClip = null
            return file.absolutePath
        } catch (error: Exception) { next.release(); file.delete(); throw error }
    }
    private fun complete(lease: String): Map<String, Any> {
        if (recorder == null) {
            val prior = lastClip
            check(prior?.get("owner") == lease)
            return prior!!
        }
        check(owner == lease)
        val source = recorder!!; val file = currentFile!!
        recorder = null; currentFile = null; owner = null
        // Android can already have stopped by the time the max-duration callback arrives.
        try { source.stop() } catch (_: RuntimeException) { } finally { source.release() }
        try {
            val metadata = MediaMetadataRetriever()
            val duration: Long
            try {
                metadata.setDataSource(file.absolutePath)
                duration = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0
            } finally { metadata.release() }
            check(duration in 1L..120000L && file.length() in 1L..10485760L)
            val clip = mapOf<String, Any>("owner" to lease, "path" to file.absolutePath,
                "durationMs" to duration, "sizeBytes" to file.length())
            lastClip = clip
            return clip
        } catch (error: Exception) { file.delete(); lastClip = null; throw error }
    }
    private fun deleteOwned(lease: String, path: String?) {
        check(path != null)
        val file = File(path).canonicalFile
        check(file.parentFile == directory && file.name.startsWith("$lease-") && file.name.endsWith(".m4a"))
        if (currentFile?.canonicalFile == file) cancel(lease) else file.delete()
        if (lastClip?.get("path") == file.path) lastClip = null
    }
    private fun cancel(lease: String) {
        if (pendingOwner == lease) {
            pending?.error("CANCELLED", "Đã hủy yêu cầu ghi âm.", null); pending = null; pendingOwner = null
        }
        if (owner == lease) {
            val old = recorder; recorder = null; owner = null
            try { old?.stop() } catch (_: RuntimeException) { } finally { old?.release() }
            currentFile?.delete(); currentFile = null
        }
        val clip = lastClip
        if (clip != null && clip["owner"] == lease) { lastClip = null; deleteOwned(lease, clip["path"] as String) }
    }
    fun hostStopped() {
        foreground = false
        owner?.let { val lease = it; cancel(lease); channel.invokeMethod("failed", mapOf("owner" to lease)) }
        pendingOwner?.let { cancel(it) }
    }
    fun hostStarted() { foreground = true }
    fun close() { hostStopped(); channel.setMethodCallHandler(null) }
}
