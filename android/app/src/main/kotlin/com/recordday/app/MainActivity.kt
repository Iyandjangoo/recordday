package com.recordday.app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer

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
                                    MediaSaver.saveToGallery(this, File(path), isVideo)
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

                    "killBackgroundApps" -> result.success(killBackgroundApps())
                    "openApp" -> {
                        val packageName = call.argument<String>("packageName")
                        result.success(packageName != null && openApp(packageName))
                    }

                    "minimizeApp" -> {
                        moveTaskToBack(true)
                        result.success(true)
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

                    "stopScreenRecording" -> {
                        ScreenRecordEngine.stop(this) { map ->
                            mainHandler.post { result.success(map) }
                        }
                    }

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
