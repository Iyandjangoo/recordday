package com.recordday.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.MediaStore
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.LayoutInflater
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import java.io.File
import kotlin.math.abs
import kotlin.math.max

/** Menyimpan hasil rekaman ke folder RecordDay + Galeri HP. */
object MediaSaver {
    fun saveToGallery(context: Context, file: File, isVideo: Boolean): String? {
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
        val resolver = context.contentResolver
        val uri = resolver.insert(collection, values) ?: return null
        return try {
            resolver.openOutputStream(uri)?.use { output ->
                file.inputStream().use { input -> input.copyTo(output) }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            }
            uri.toString()
        } catch (_: Exception) {
            try {
                resolver.delete(uri, null, null)
            } catch (_: Exception) {
            }
            null
        }
    }

    /**
     * Validasi hasil rekaman, pindahkan ke folder aplikasi RecordDay,
     * lalu salin ke Galeri HP (Movies/RecordDay). File < 100 KB dibuang.
     */
    fun finalizeRecording(context: Context, file: File): Map<String, Any>? {
        val size = file.length()
        if (size < 100 * 1024) {
            try {
                file.delete()
            } catch (_: Exception) {
            }
            return null
        }
        val base = context.getExternalFilesDir(null) ?: context.filesDir
        val appDir = File(base, "RecordDay")
        if (!appDir.exists()) appDir.mkdirs()
        val target = File(appDir, file.name)
        try {
            file.copyTo(target, overwrite = true)
            file.delete()
        } catch (_: Exception) {
            return null
        }
        val uri = saveToGallery(context, target, true)
        return mapOf(
            "path" to target.absolutePath,
            "size" to target.length(),
            "uri" to (uri ?: "")
        )
    }
}

/**
 * Inti rekam layar: MediaProjection + MediaRecorder + VirtualDisplay.
 * Semua dijalankan di main thread (MediaRecorder butuh Looper).
 */
object ScreenRecordEngine {
    var listener: ((String, Map<String, Any>?) -> Unit)? = null

    private val mainHandler = Handler(Looper.getMainLooper())
    private var mediaRecorder: MediaRecorder? = null
    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var outputFile: File? = null

    private var startedAtElapsed = 0L
    private var pausedAtElapsed = 0L
    private var pausedTotal = 0L

    var isRecording = false
        private set
    var isPaused = false
        private set

    val outputPath: String?
        get() = outputFile?.absolutePath

    fun elapsedMs(): Long {
        if (!isRecording) return 0
        val now = SystemClock.elapsedRealtime()
        var total = now - startedAtElapsed - pausedTotal
        if (isPaused && pausedAtElapsed > 0) total -= (now - pausedAtElapsed)
        return if (total < 0) 0 else total
    }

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
            mainHandler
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
        startedAtElapsed = SystemClock.elapsedRealtime()
        pausedAtElapsed = 0L
        pausedTotal = 0L
        return true
    }

    fun pause(): Boolean {
        if (!isRecording || isPaused) return false
        return try {
            mediaRecorder?.pause()
            isPaused = true
            pausedAtElapsed = SystemClock.elapsedRealtime()
            true
        } catch (_: Exception) {
            false
        }
    }

    fun resume(): Boolean {
        if (!isRecording || !isPaused) return false
        return try {
            mediaRecorder?.resume()
            if (pausedAtElapsed > 0) {
                pausedTotal += SystemClock.elapsedRealtime() - pausedAtElapsed
                pausedAtElapsed = 0L
            }
            isPaused = false
            true
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Hentikan recorder & projection, validasi file, simpan ke folder
     * RecordDay + Galeri HP. [onFinished] dipanggil di main thread.
     */
    fun stop(
        context: Context,
        notify: Boolean = false,
        onFinished: ((Map<String, Any>?) -> Unit)? = null
    ) {
        if (!isRecording) {
            onFinished?.invoke(null)
            return
        }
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
        pausedAtElapsed = 0L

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
        startedAtElapsed = 0L
        pausedTotal = 0L

        try {
            context.stopService(Intent(context, ScreenRecordService::class.java))
        } catch (_: Exception) {
        }

        if (stopFailed || file == null) {
            try {
                file?.delete()
            } catch (_: Exception) {
            }
            listener?.invoke(
                "recordingError",
                mapOf("message" to "Rekaman gagal: MediaRecorder tidak menghasilkan video")
            )
            onFinished?.invoke(null)
            return
        }

        Thread {
            val result = MediaSaver.finalizeRecording(context, file)
            mainHandler.post {
                if (result == null) {
                    listener?.invoke(
                        "recordingError",
                        mapOf("message" to "Hasil rekaman terlalu kecil atau gagal disimpan")
                    )
                }
                if (notify) {
                    listener?.invoke("recordingStopped", result ?: emptyMap())
                }
                onFinished?.invoke(result)
            }
        }.start()
    }

    fun status(): Map<String, Any> {
        return mapOf(
            "recording" to isRecording,
            "paused" to isPaused,
            "elapsedMs" to elapsedMs(),
            "path" to (outputFile?.absolutePath ?: "")
        )
    }
}

/**
 * Foreground service yang memegang MediaProjection + MediaRecorder + overlay.
 * Tetap hidup walau aplikasi di-minimize atau di-swipe dari recent apps.
 */
class ScreenRecordService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null

    private var floatRoot: View? = null
    private var floatParams: WindowManager.LayoutParams? = null
    private var actionPanel: View? = null
    private var headerText: TextView? = null
    private var pauseButton: TextView? = null
    private var expanded = true

    private var drawRoot: View? = null
    private var drawView: DrawView? = null

    private val timerRunnable = object : Runnable {
        override fun run() {
            val elapsed = formatElapsed(ScreenRecordEngine.elapsedMs())
            headerText?.text = if (ScreenRecordEngine.isPaused) "● JEDA  $elapsed" else "● REC  $elapsed"
            pauseButton?.text = if (ScreenRecordEngine.isPaused) "Lanjut" else "Jeda"
            handler.postDelayed(this, 1000)
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action != ACTION_START) {
            stopSelf()
            return START_NOT_STICKY
        }

        createNotificationChannel()
        if (!startForegroundSafely(buildNotification())) {
            ScreenRecordEngine.listener?.invoke(
                "recordingError",
                mapOf("message" to "Foreground service gagal dimulai")
            )
            stopSelf()
            return START_NOT_STICKY
        }

        val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, android.app.Activity.RESULT_CANCELED)
        val data: Intent? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(EXTRA_DATA, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(EXTRA_DATA)
        }
        val audio = intent.getBooleanExtra(EXTRA_AUDIO, false)
        val fps = intent.getIntExtra(EXTRA_FPS, 30)
        val bitrate = intent.getIntExtra(EXTRA_BITRATE, 8_000_000)
        val longSide = intent.getIntExtra(EXTRA_LONG_SIDE, 1920)

        if (data == null) {
            ScreenRecordEngine.listener?.invoke(
                "recordingError",
                mapOf("message" to "Izin rekam layar ditolak")
            )
            stopSelf()
            return START_NOT_STICKY
        }

        val started = ScreenRecordEngine.start(this, resultCode, data, audio, fps, bitrate, longSide)
        if (!started) {
            ScreenRecordEngine.listener?.invoke(
                "recordingError",
                mapOf("message" to "MediaRecorder gagal dimulai")
            )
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

    override fun onDestroy() {
        instance = null
        handler.removeCallbacksAndMessages(null)
        removeDrawOverlay()
        removeOverlay()
        if (ScreenRecordEngine.isRecording) {
            ScreenRecordEngine.stop(this)
        }
        super.onDestroy()
    }

    /** Overlay hanya tampil saat RecordDay tidak terlihat (di atas game/Home). */
    fun syncOverlayVisibility() {
        if (AppVisibility.foreground) {
            removeOverlay()
        } else {
            showOverlay()
        }
    }

    private fun overlayType(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
    }

    private fun canOverlay(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            android.provider.Settings.canDrawOverlays(this)
    }

    private fun showOverlay() {
        if (floatRoot != null || !canOverlay()) return
        val manager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        windowManager = manager

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        )
        params.gravity = Gravity.TOP or Gravity.START
        params.x = dp(16)
        params.y = dp(200)
        floatParams = params

        val root = LayoutInflater.from(this).inflate(R.layout.float_panel, null)
        headerText = root.findViewById(R.id.dragHandle)
        actionPanel = root.findViewById(R.id.actionPanel)
        pauseButton = root.findViewById(R.id.btnPause)

        root.findViewById<View>(R.id.btnPause).setOnClickListener {
            if (ScreenRecordEngine.isPaused) {
                if (ScreenRecordEngine.resume()) {
                    ScreenRecordEngine.listener?.invoke("recordingResumed", null)
                }
            } else {
                if (ScreenRecordEngine.pause()) {
                    ScreenRecordEngine.listener?.invoke("recordingPaused", null)
                }
            }
            updatePanelViews()
        }

        root.findViewById<View>(R.id.btnStop).setOnClickListener {
            ScreenRecordEngine.stop(this, notify = true) { _ ->
                removeDrawOverlay()
                removeOverlay()
                bringAppToFront()
                stopSelf()
            }
        }

        root.findViewById<View>(R.id.btnDraw).setOnClickListener {
            showDrawOverlay()
        }

        headerText?.setOnTouchListener(dragListener())
        try {
            manager.addView(root, params)
        } catch (_: Exception) {
            return
        }
        floatRoot = root
        updatePanelViews()
        handler.post(timerRunnable)
    }

    private fun updatePanelViews() {
        val elapsed = formatElapsed(ScreenRecordEngine.elapsedMs())
        headerText?.text = if (ScreenRecordEngine.isPaused) "● JEDA  $elapsed" else "● REC  $elapsed"
        pauseButton?.text = if (ScreenRecordEngine.isPaused) "Lanjut" else "Jeda"
    }

    private fun dragListener(): View.OnTouchListener {
        var initialX = 0
        var initialY = 0
        var touchX = 0f
        var touchY = 0f
        return View.OnTouchListener { _, event ->
            val params = floatParams
            val manager = windowManager
            val root = floatRoot
            if (params == null || manager == null || root == null) {
                false
            } else {
                when (event.action) {
                    MotionEvent.ACTION_DOWN -> {
                        initialX = params.x
                        initialY = params.y
                        touchX = event.rawX
                        touchY = event.rawY
                        true
                    }

                    MotionEvent.ACTION_MOVE -> {
                        params.x = initialX + (event.rawX - touchX).toInt()
                        params.y = initialY + (event.rawY - touchY).toInt()
                        try {
                            manager.updateViewLayout(root, params)
                        } catch (_: Exception) {
                        }
                        true
                    }

                    MotionEvent.ACTION_UP -> {
                        if (abs(event.rawX - touchX) < 12 && abs(event.rawY - touchY) < 12) {
                            expanded = !expanded
                            actionPanel?.visibility = if (expanded) View.VISIBLE else View.GONE
                        }
                        true
                    }

                    else -> false
                }
            }
        }
    }

    private fun removeOverlay() {
        handler.removeCallbacks(timerRunnable)
        val root = floatRoot ?: return
        try {
            windowManager?.removeView(root)
        } catch (_: Exception) {
        }
        floatRoot = null
        actionPanel = null
        headerText = null
        pauseButton = null
    }

    private fun showDrawOverlay() {
        if (drawRoot != null || !canOverlay()) return
        val manager = windowManager ?: return
        val root = FrameLayout(this)
        val view = DrawView(this)
        root.addView(
            view,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        val toolbar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(dp(8), dp(6), dp(8), dp(6))
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(Color.parseColor("#EE101820"))
            }
        }
        for (color in DRAW_COLORS) {
            toolbar.addView(toolbarDot(color) { view.setStrokeColor(color) })
        }
        toolbar.addView(toolbarButton("Undo") { view.undo() })
        toolbar.addView(toolbarButton("Hapus") { view.clear() })
        toolbar.addView(toolbarButton("Tutup") { removeDrawOverlay() })

        root.addView(
            toolbar,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
                bottomMargin = dp(36)
            }
        )

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            overlayType(),
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        )
        params.gravity = Gravity.TOP or Gravity.START
        try {
            manager.addView(root, params)
        } catch (_: Exception) {
            return
        }
        drawRoot = root
        drawView = view
    }

    private fun removeDrawOverlay() {
        val root = drawRoot ?: return
        try {
            windowManager?.removeView(root)
        } catch (_: Exception) {
        }
        drawRoot = null
        drawView = null
    }

    private fun toolbarButton(label: String, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = label
            setTextColor(Color.WHITE)
            textSize = 11f
            setPadding(dp(9), dp(6), dp(9), dp(6))
            setOnClickListener { onClick() }
        }
    }

    private fun toolbarDot(color: Int, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = "●"
            setTextColor(color)
            textSize = 20f
            setPadding(dp(6), dp(2), dp(6), dp(2))
            setOnClickListener { onClick() }
        }
    }

    private fun bringAppToFront() {
        try {
            startActivity(
                Intent(this, MainActivity::class.java).addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            )
        } catch (_: Exception) {
        }
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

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
            .setContentTitle("RecordDay Sedang Merekam")
            .setContentText("Ketuk untuk membuka RecordDay")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .build()
    }

    private fun startForegroundSafely(notification: Notification): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            true
        } catch (_: Exception) {
            false
        }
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
        private val DRAW_COLORS = listOf(
            Color.RED,
            Color.parseColor("#2196F3"),
            Color.parseColor("#FFC107"),
            Color.parseColor("#2ECC71"),
            Color.WHITE
        )

        fun formatElapsed(ms: Long): String {
            val totalSeconds = ms / 1000
            val hours = totalSeconds / 3600
            val minutes = (totalSeconds % 3600) / 60
            val seconds = totalSeconds % 60
            return if (hours > 0) {
                "%d:%02d:%02d".format(hours, minutes, seconds)
            } else {
                "%02d:%02d".format(minutes, seconds)
            }
        }
    }
}

/** Kanvas corat-coret transparan di atas aplikasi lain. */
class DrawView(context: Context) : View(context) {
    private val paths = ArrayList<Path>()
    private var current: Path? = null
    private val paint = Paint().apply {
        isAntiAlias = true
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
        strokeWidth = 7f
        color = Color.RED
    }

    fun setStrokeColor(color: Int) {
        paint.color = color
    }

    fun undo() {
        if (paths.isNotEmpty()) paths.removeAt(paths.size - 1)
        invalidate()
    }

    fun clear() {
        paths.clear()
        current = null
        invalidate()
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        for (path in paths) canvas.drawPath(path, paint)
        current?.let { canvas.drawPath(it, paint) }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.action) {
            MotionEvent.ACTION_DOWN -> {
                val path = Path()
                path.moveTo(event.x, event.y)
                current = path
            }

            MotionEvent.ACTION_MOVE -> current?.lineTo(event.x, event.y)
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                current?.let { paths.add(it) }
                current = null
            }

            else -> return false
        }
        invalidate()
        return true
    }
}

/** Status aplikasi RecordDay terlihat atau tidak (dipakai bubble overlay). */
object AppVisibility {
    @Volatile
    var foreground = false
}
