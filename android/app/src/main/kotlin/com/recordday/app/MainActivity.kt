package com.recordday.app

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.MediaStore
import android.util.DisplayMetrics
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import kotlin.math.max

class MainActivity : FlutterActivity() {
    private val channelName = "recordday/native"
    private val eventChannelName = "recordday/native_events"
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingStartResult: MethodChannel.Result? = null
    private var pendingConfig: Map<String, Any>? = null

    override fun onResume() {
        super.onResume()
        AppVisibility.foreground = true
        ScreenRecordService.instance?.syncOverlayVisibility()
    }

    override fun onPause() {
        AppVisibility.foreground = false
        ScreenRecordService.instance?.syncOverlayVisibility()
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val eventChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
        ScreenRecordEngine.listener = { method, args ->
            mainHandler.post {
                try {
                    eventChannel.invokeMethod(method, args)
                } catch (_: Exception) {
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveToGallery" -> {
                        val path = call.argument<String>("path")
                        val isVideo = call.argument<Boolean>("isVideo") ?: false
                        if (path == null) {
                            result.error("bad_args", "path kosong", null)
                        } else {
                            Thread {
                                val uri = try {
                                    saveToGallery(File(path), isVideo)
                                } catch (e: Exception) {
                                    null
                                }
                                mainHandler.post { result.success(uri) }
                            }.start()
                        }
                    }

                    "videoInfo" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("bad_args", "path kosong", null)
                        } else {
                            Thread {
                                val info = try {
                                    videoInfo(File(path))
                                } catch (e: Exception) {
                                    null
                                }
                                mainHandler.post { result.success(info) }
                            }.start()
                        }
                    }

                    "videoThumbnail" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("bad_args", "path kosong", null)
                        } else {
                            Thread {
                                val thumb = try {
                                    videoThumbnail(File(path))
                                } catch (e: Exception) {
                                    null
                                }
                                mainHandler.post { result.success(thumb) }
                            }.start()
                        }
                    }

                    "exportVideo" -> {
                        val input = call.argument<String>("inputPath")
                        val output = call.argument<String>("outputPath")
                        val startMs = call.argument<Number>("startMs")?.toLong() ?: 0L
                        val endMs = call.argument<Number>("endMs")?.toLong() ?: 0L
                        val speed = call.argument<Double>("speed") ?: 1.0
                        if (input == null || output == null) {
                            result.error("bad_args", "input/output kosong", null)
                        } else {
                            Thread {
                                val exported = try {
                                    exportVideo(File(input), File(output), startMs, endMs, speed)
                                } catch (e: Exception) {
                                    null
                                }
                                mainHandler.post { result.success(exported) }
                            }.start()
                        }
                    }

                    "batteryTemperature" -> result.success(batteryTemperature())
                    "killBackgroundApps" -> result.success(killBackgroundApps())
                    "openApp" -> {
                        val packageName = call.argument<String>("packageName")
                        result.success(packageName != null && openApp(packageName))
                    }

                    "startScreenRecording" -> {
                        if (ScreenRecordEngine.isRecording) {
                            result.success(false)
                        } else {
                            pendingConfig = mapOf(
                                "audio" to (call.argument<Boolean>("audio") ?: false),
                                "fps" to (call.argument<Number>("fps")?.toInt() ?: 30),
                                "bitrate" to (call.argument<Number>("bitrate")?.toInt() ?: 8_000_000),
                                "longSide" to (call.argument<Number>("longSide")?.toInt() ?: 1920),
                            )
                            pendingStartResult = result
                            val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                            startActivityForResult(manager.createScreenCaptureIntent(), REQUEST_SCREEN_CAPTURE)
                        }
                    }

                    "stopScreenRecording" -> result.success(ScreenRecordEngine.stop(this))
                    "pauseScreenRecording" -> result.success(ScreenRecordEngine.pause())
                    "resumeScreenRecording" -> result.success(ScreenRecordEngine.resume())
                    "screenRecordingStatus" -> result.success(ScreenRecordEngine.status())

                    else -> result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_SCREEN_CAPTURE) return
        val pending = pendingStartResult
        val config = pendingConfig
        pendingStartResult = null
        pendingConfig = null

        if (resultCode != Activity.RESULT_OK || data == null || config == null) {
            pending?.success(false)
            return
        }

        val serviceIntent = Intent(this, ScreenRecordService::class.java).apply {
            action = ScreenRecordService.ACTION_START
            putExtra(ScreenRecordService.EXTRA_RESULT_CODE, resultCode)
            putExtra(ScreenRecordService.EXTRA_DATA, data)
            putExtra(ScreenRecordService.EXTRA_AUDIO, config["audio"] as Boolean)
            putExtra(ScreenRecordService.EXTRA_FPS, config["fps"] as Int)
            putExtra(ScreenRecordService.EXTRA_BITRATE, config["bitrate"] as Int)
            putExtra(ScreenRecordService.EXTRA_LONG_SIDE, config["longSide"] as Int)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(serviceIntent)
        } else {
            startService(serviceIntent)
        }
        pending?.success(true)
    }

    /** Salin file ke MediaStore supaya muncul di Galeri HP (Movies/RecordDay). */
    private fun saveToGallery(file: File, isVideo: Boolean): String? {
        if (!file.exists()) return null
        val mime = when {
            isVideo -> "video/mp4"
            file.extension.lowercase() == "png" -> "image/png"
            file.extension.lowercase() == "webp" -> "image/webp"
            else -> "image/jpeg"
        }
        val collection = if (isVideo) {
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        } else {
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, file.name)
            put(MediaStore.MediaColumns.MIME_TYPE, mime)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    (if (isVideo) Environment.DIRECTORY_MOVIES else Environment.DIRECTORY_PICTURES) + "/RecordDay"
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val uri = contentResolver.insert(collection, values) ?: return null
        return try {
            contentResolver.openOutputStream(uri)?.use { output ->
                file.inputStream().use { input -> input.copyTo(output) }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
            }
            uri.toString()
        } catch (e: Exception) {
            try {
                contentResolver.delete(uri, null, null)
            } catch (_: Exception) {
            }
            null
        }
    }

    private fun videoInfo(file: File): Map<String, Any> {
        var durationMs = 0L
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(file.absolutePath)
            durationMs = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 0L
        } catch (_: Exception) {
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
        return mapOf("durationMs" to durationMs, "size" to file.length())
    }

    private fun videoThumbnail(file: File): String? {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(file.absolutePath)
            val bitmap: Bitmap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                retriever.getScaledFrameAtTime(
                    1_000_000,
                    MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                    480,
                    270
                )
            } else {
                retriever.getFrameAtTime(1_000_000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            } ?: return null
            val out = File(cacheDir, "thumb_${file.nameWithoutExtension}.jpg")
            FileOutputStream(out).use { stream ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, 80, stream)
            }
            bitmap.recycle()
            return out.absolutePath
        } catch (_: Exception) {
            return null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }

    /** Potong video dan/atau ubah kecepatan tanpa encode ulang (MediaExtractor + MediaMuxer). */
    private fun exportVideo(input: File, output: File, startMs: Long, endMs: Long, speed: Double): String? {
        if (!input.exists()) return null
        val safeSpeed = if (speed <= 0.0) 1.0 else speed
        val startUs = startMs * 1000
        val endUs = if (endMs > startMs) endMs * 1000 else Long.MAX_VALUE
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        try {
            extractor.setDataSource(input.absolutePath)
            val activeMuxer = MediaMuxer(output.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            muxer = activeMuxer

            val trackMap = HashMap<Int, Int>()
            for (i in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(android.media.MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/") || mime.startsWith("audio/")) {
                    trackMap[i] = activeMuxer.addTrack(format)
                }
            }
            if (trackMap.isEmpty()) return null

            activeMuxer.start()
            val buffer = ByteBuffer.allocateDirect(2 * 1024 * 1024)
            val info = MediaCodec.BufferInfo()

            for ((track, muxTrack) in trackMap) {
                for (selected in trackMap.keys) {
                    extractor.unselectTrack(selected)
                }
                extractor.selectTrack(track)
                extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
                var lastPts = -1L
                while (true) {
                    val size = extractor.readSampleData(buffer, 0)
                    if (size < 0) break
                    val time = extractor.sampleTime
                    if (time > endUs) break
                    if (time >= 0) {
                        var pts = ((time - startUs) / safeSpeed).toLong()
                        if (pts < 0) pts = 0
                        if (pts > lastPts) {
                            info.offset = 0
                            info.size = size
                            info.presentationTimeUs = pts
                            info.flags = if ((extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                                MediaCodec.BUFFER_FLAG_KEY_FRAME
                            } else {
                                0
                            }
                            activeMuxer.writeSampleData(muxTrack, buffer, info)
                            lastPts = pts
                        }
                    }
                    extractor.advance()
                }
            }

            activeMuxer.stop()
            return output.absolutePath
        } catch (e: Exception) {
            try {
                output.delete()
            } catch (_: Exception) {
            }
            return null
        } finally {
            try {
                muxer?.release()
            } catch (_: Exception) {
            }
            try {
                extractor.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun batteryTemperature(): Double? {
        return try {
            val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            val tenths = intent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Int.MIN_VALUE) ?: Int.MIN_VALUE
            if (tenths == Int.MIN_VALUE) null else tenths / 10.0
        } catch (_: Exception) {
            null
        }
    }

    private fun killBackgroundApps(): Boolean {
        return try {
            val manager = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
            val myPid = android.os.Process.myPid()
            manager.runningAppProcesses?.forEach { process ->
                if (process.pid != myPid) {
                    manager.killBackgroundProcesses(process.processName)
                }
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openApp(packageName: String): Boolean {
        return try {
            val intent = packageManager.getLaunchIntentForPackage(packageName)
            if (intent == null) {
                false
            } else {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                true
            }
        } catch (_: Exception) {
            false
        }
    }

    companion object {
        private const val REQUEST_SCREEN_CAPTURE = 8848
    }
}

/**
 * Foreground service yang menahan MediaProjection + MediaRecorder tetap hidup
 * saat aplikasi di background (mis. saat merekam game).
 */
class ScreenRecordService : Service() {    private var windowManager: WindowManager? = null
    private var overlayRoot: android.widget.LinearLayout? = null
    private var overlayPanel: android.widget.LinearLayout? = null
    private var overlayParams: WindowManager.LayoutParams? = null
    private var pauseButton: android.widget.TextView? = null
    private var overlayExpanded = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action != ACTION_START) {
            stopSelf()
            return START_NOT_STICKY
        }

        createNotificationChannel()
        val notification = buildNotification()
        val audio = intent.getBooleanExtra(EXTRA_AUDIO, false)
        val foregroundStarted = startForegroundSafely(notification, audio)
        if (!foregroundStarted) {
            ScreenRecordEngine.listener?.invoke(
                "recordingError",
                mapOf("message" to "Foreground service gagal dimulai")
            )
            stopSelf()
            return START_NOT_STICKY
        }

        val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, Activity.RESULT_CANCELED)
        val data: Intent? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(EXTRA_DATA, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(EXTRA_DATA)
        }
        val fps = intent.getIntExtra(EXTRA_FPS, 30)
        val bitrate = intent.getIntExtra(EXTRA_BITRATE, 8_000_000)
        val longSide = intent.getIntExtra(EXTRA_LONG_SIDE, 1920)

        if (resultCode != Activity.RESULT_OK || data == null) {
            ScreenRecordEngine.listener?.invoke(
                "recordingError",
                mapOf("message" to "Izin rekam layar ditolak")
            )
            stopForeground(true)
            stopSelf()
            return START_NOT_STICKY
        }

        val started = ScreenRecordEngine.start(
            this,
            resultCode,
            data,
            audio,
            fps,
            bitrate,
            longSide
        )
        if (!started) {
            ScreenRecordEngine.listener?.invoke(
                "recordingError",
                mapOf("message" to "MediaRecorder gagal dimulai")
            )
            stopForeground(true)
            stopSelf()
            return START_NOT_STICKY
        }

        ScreenRecordEngine.listener?.invoke(
            "recordingStarted",
            mapOf("path" to (ScreenRecordEngine.outputPath ?: ""))
        )
        syncOverlayVisibility()
        return START_NOT_STICKY
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onDestroy() {
        instance = null
        removeOverlay()
        super.onDestroy()
        if (ScreenRecordEngine.isRecording) {
            ScreenRecordEngine.stop(this, notify = true)
        }
    }

    /** Bubble hanya tampil saat aplikasi RecordDay tidak terlihat (di atas game). */
    fun syncOverlayVisibility() {
        if (AppVisibility.foreground) {
            removeOverlay()
        } else {
            showOverlay()
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Rekam layar RecordDay",
            NotificationManager.IMPORTANCE_LOW
        )
        channel.description = "Notifikasi saat RecordDay merekam layar"
        manager.createNotificationChannel(channel)
    }

    private fun startForegroundSafely(notification: Notification, audio: Boolean): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                var types = ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
                if (audio) types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                startForeground(NOTIFICATION_ID, notification, types)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            true
        } catch (_: Exception) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
                    )
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("RecordDay")
            .setContentText("Sedang merekam layar...")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .build()
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    /** Bubble melayang di atas aplikasi lain (butuh izin SYSTEM_ALERT_WINDOW). */
    private fun showOverlay() {
        if (overlayRoot != null) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            !android.provider.Settings.canDrawOverlays(this)
        ) {
            return
        }

        val manager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        windowManager = manager
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            },
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            android.graphics.PixelFormat.TRANSLUCENT
        )
        params.gravity = android.view.Gravity.TOP or android.view.Gravity.START
        params.x = dp(18)
        params.y = dp(220)
        overlayParams = params

        val root = android.widget.LinearLayout(this).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = android.view.Gravity.CENTER_HORIZONTAL
            setPadding(dp(6), dp(6), dp(6), dp(6))
            background = android.graphics.drawable.GradientDrawable().apply {
                shape = android.graphics.drawable.GradientDrawable.RECTANGLE
                cornerRadius = dp(22).toFloat()
                setColor(android.graphics.Color.WHITE)
                setStroke(dp(1), android.graphics.Color.parseColor("#E3EDF9"))
            }
            elevation = dp(8).toFloat()
        }

        val header = android.widget.TextView(this).apply {
            text = "● REC"
            setTextColor(android.graphics.Color.parseColor("#FF0000"))
            textSize = 12f
            gravity = android.view.Gravity.CENTER
            setPadding(dp(6), dp(4), dp(6), dp(4))
        }
        header.setOnTouchListener(dragListener())
        root.addView(header)

        val panel = android.widget.LinearLayout(this).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            visibility = android.view.View.GONE
        }

        val pause = actionButton("Jeda", android.graphics.Color.parseColor("#102A43")) {
            if (ScreenRecordEngine.isPaused) {
                if (ScreenRecordEngine.resume()) {
                    ScreenRecordEngine.listener?.invoke("recordingResumed", null)
                }
            } else {
                if (ScreenRecordEngine.pause()) {
                    ScreenRecordEngine.listener?.invoke("recordingPaused", null)
                }
            }
            pauseButton?.text = if (ScreenRecordEngine.isPaused) "Lanjut" else "Jeda"
        }
        pauseButton = pause
        panel.addView(pause)
        panel.addView(actionButton("Stop", android.graphics.Color.parseColor("#FF0000")) {
            ScreenRecordEngine.stop(this, notify = true)
        })
        root.addView(panel)
        overlayPanel = panel
        overlayRoot = root

        try {
            manager.addView(root, params)
        } catch (_: Exception) {
            overlayRoot = null
            overlayPanel = null
            pauseButton = null
        }
    }

    private fun actionButton(label: String, color: Int, onClick: () -> Unit): android.widget.TextView {
        return android.widget.TextView(this).apply {
            text = label
            setTextColor(color)
            textSize = 11f
            gravity = android.view.Gravity.CENTER
            setPadding(dp(10), dp(9), dp(10), dp(9))
            setOnClickListener { onClick() }
        }
    }

    private fun dragListener(): android.view.View.OnTouchListener {
        var initialX = 0
        var initialY = 0
        var touchX = 0f
        var touchY = 0f
        return android.view.View.OnTouchListener { _, event ->
            val params = overlayParams
            val manager = windowManager
            val root = overlayRoot
            if (params == null || manager == null || root == null) {
                false
            } else {
                when (event.action) {
                    android.view.MotionEvent.ACTION_DOWN -> {
                        initialX = params.x
                        initialY = params.y
                        touchX = event.rawX
                        touchY = event.rawY
                        true
                    }

                    android.view.MotionEvent.ACTION_MOVE -> {
                        params.x = initialX + (event.rawX - touchX).toInt()
                        params.y = initialY + (event.rawY - touchY).toInt()
                        try {
                            manager.updateViewLayout(root, params)
                        } catch (_: Exception) {
                        }
                        true
                    }

                    android.view.MotionEvent.ACTION_UP -> {
                        if (kotlin.math.abs(event.rawX - touchX) < 12 &&
                            kotlin.math.abs(event.rawY - touchY) < 12
                        ) {
                            overlayExpanded = !overlayExpanded
                            overlayPanel?.visibility =
                                if (overlayExpanded) android.view.View.VISIBLE else android.view.View.GONE
                        }
                        true
                    }

                    else -> false
                }
            }
        }
    }

    private fun removeOverlay() {
        val root = overlayRoot ?: return
        try {
            windowManager?.removeView(root)
        } catch (_: Exception) {
        }
        overlayRoot = null
        overlayPanel = null
        pauseButton = null
    }

    companion object {
        var instance: ScreenRecordService? = null
        const val ACTION_START = "com.recordday.app.action.START"
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_DATA = "data"
        const val EXTRA_AUDIO = "audio"
        const val EXTRA_FPS = "fps"
        const val EXTRA_BITRATE = "bitrate"
        const val EXTRA_LONG_SIDE = "longSide"
        private const val CHANNEL_ID = "recordday_recording"
        private const val NOTIFICATION_ID = 4242
    }
}

/**
 * Inti rekam layar: MediaProjection + MediaRecorder + VirtualDisplay.
 * Semua dijalankan di main thread (MediaRecorder butuh Looper).
 */
object ScreenRecordEngine {
    var listener: ((String, Map<String, Any>?) -> Unit)? = null

    private var mediaRecorder: MediaRecorder? = null
    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var outputFile: File? = null

    var isRecording = false
        private set
    var isPaused = false
        private set
    var startedAt = 0L
        private set

    val outputPath: String?
        get() = outputFile?.absolutePath

    fun start(
        context: Context,
        resultCode: Int,
        data: Intent,
        audio: Boolean,
        fps: Int,
        bitrate: Int,
        longSide: Int
    ): Boolean {
        if (isRecording) return false

        val metrics = DisplayMetrics()
        val windowManager = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = windowManager.currentWindowMetrics.bounds
            metrics.widthPixels = bounds.width()
            metrics.heightPixels = bounds.height()
            metrics.densityDpi = context.resources.displayMetrics.densityDpi
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay.getRealMetrics(metrics)
        }

        val rawWidth = metrics.widthPixels
        val rawHeight = metrics.heightPixels
        if (rawWidth <= 0 || rawHeight <= 0) return false
        val scale = longSide.toDouble() / max(rawWidth, rawHeight).toDouble()
        var width = (rawWidth * scale).toInt()
        var height = (rawHeight * scale).toInt()
        width -= width % 2
        height -= height % 2
        if (width < 2 || height < 2) return false

        val dir = File(context.cacheDir, "RecordDay")
        if (!dir.exists() && !dir.mkdirs()) return false
        val file = File(dir, "RecordDay_${System.currentTimeMillis()}.mp4")

        val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(context)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }

        try {
            recorder.setVideoSource(MediaRecorder.VideoSource.SURFACE)
            if (audio) recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            recorder.setVideoEncoder(MediaRecorder.VideoEncoder.H264)
            if (audio) recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            recorder.setVideoSize(width, height)
            recorder.setVideoFrameRate(fps)
            recorder.setVideoEncodingBitRate(bitrate)
            if (audio) {
                recorder.setAudioChannels(1)
                recorder.setAudioSamplingRate(44100)
                recorder.setAudioEncodingBitRate(96000)
            }
            recorder.setOutputFile(file.absolutePath)
            recorder.prepare()
        } catch (_: Exception) {
            try {
                recorder.release()
            } catch (_: Exception) {
            }
            file.delete()
            return false
        }

        val projectionManager =
            context.getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        val projection = try {
            projectionManager.getMediaProjection(resultCode, data)
        } catch (_: Exception) {
            null
        }
        if (projection == null) {
            try {
                recorder.release()
            } catch (_: Exception) {
            }
            file.delete()
            return false
        }

        projection.registerCallback(
            object : MediaProjection.Callback() {
                override fun onStop() {
                    stop(context, notify = true)
                }
            },
            Handler(Looper.getMainLooper())
        )

        val surface = recorder.surface
        val display = projection.createVirtualDisplay(
            "RecordDay",
            width,
            height,
            metrics.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            surface,
            null,
            null
        )
        if (display == null) {
            try {
                projection.stop()
            } catch (_: Exception) {
            }
            try {
                recorder.release()
            } catch (_: Exception) {
            }
            file.delete()
            return false
        }

        try {
            recorder.start()
        } catch (_: Exception) {
            try {
                display.release()
            } catch (_: Exception) {
            }
            try {
                projection.stop()
            } catch (_: Exception) {
            }
            try {
                recorder.release()
            } catch (_: Exception) {
            }
            file.delete()
            return false
        }

        mediaRecorder = recorder
        mediaProjection = projection
        virtualDisplay = display
        outputFile = file
        isRecording = true
        isPaused = false
        startedAt = System.currentTimeMillis()
        return true
    }

    fun pause(): Boolean {
        if (!isRecording || isPaused) return false
        return try {
            mediaRecorder?.pause()
            isPaused = true
            true
        } catch (_: Exception) {
            false
        }
    }

    fun resume(): Boolean {
        if (!isRecording || !isPaused) return false
        return try {
            mediaRecorder?.resume()
            isPaused = false
            true
        } catch (_: Exception) {
            false
        }
    }

    fun stop(context: Context, notify: Boolean = false): Map<String, Any>? {
        if (!isRecording) return null
        val recorder = mediaRecorder
        val file = outputFile

        // MediaRecorder.stop() saat paused bisa melempar error di sebagian HP.
        if (isPaused) {
            try {
                recorder?.resume()
            } catch (_: Exception) {
            }
        }
        isRecording = false
        isPaused = false

        var stopFailed = false
        try {
            recorder?.stop()
        } catch (_: RuntimeException) {
            stopFailed = true
        }
        try {
            recorder?.reset()
        } catch (_: Exception) {
        }
        try {
            recorder?.release()
        } catch (_: Exception) {
        }
        mediaRecorder = null

        try {
            virtualDisplay?.release()
        } catch (_: Exception) {
        }
        virtualDisplay = null
        try {
            mediaProjection?.stop()
        } catch (_: Exception) {
        }
        mediaProjection = null
        outputFile = null

        try {
            context.stopService(Intent(context, ScreenRecordService::class.java))
        } catch (_: Exception) {
        }

        val durationMs = if (startedAt > 0) System.currentTimeMillis() - startedAt else 0L
        startedAt = 0L

        var result: Map<String, Any>? = null
        if (stopFailed || file == null) {
            try {
                file?.delete()
            } catch (_: Exception) {
            }
            listener?.invoke(
                "recordingError",
                mapOf("message" to "Rekaman gagal: MediaRecorder tidak menghasilkan video")
            )
        } else {
            val size = file.length()
            if (size < MIN_VALID_SIZE) {
                file.delete()
                listener?.invoke(
                    "recordingError",
                    mapOf("message" to "Hasil rekaman terlalu kecil (${size / 1024} KB)")
                )
            } else {
                result = mapOf(
                    "path" to file.absolutePath,
                    "size" to size,
                    "durationMs" to durationMs
                )
            }
        }

        if (notify) {
            val emptyResult: Map<String, Any> = mapOf("path" to "", "size" to 0)
            listener?.invoke("recordingStopped", result ?: emptyResult)
        }
        return result
    }

    fun status(): Map<String, Any> {
        return mapOf(
            "recording" to isRecording,
            "paused" to isPaused,
            "startedAt" to startedAt,
            "path" to (outputFile?.absolutePath ?: "")
        )
    }

    private const val MIN_VALID_SIZE = 100 * 1024L
}

/** Status aplikasi RecordDay terlihat atau tidak (dipakai bubble overlay). */
object AppVisibility {
    @Volatile
    var foreground = false
}
