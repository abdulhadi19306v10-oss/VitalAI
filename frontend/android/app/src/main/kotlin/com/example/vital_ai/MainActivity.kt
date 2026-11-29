package com.example.vital_ai

import android.Manifest
import android.content.pm.PackageManager
import android.media.MediaRecorder
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "vital_ai/audio_recorder"
        private const val REQ_RECORD_AUDIO = 4109
    }

    private var recorder: MediaRecorder? = null
    private var outputFile: File? = null
    private var pendingStartResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startRecording" -> handleStartRecording(result)
                    "stopRecording" -> handleStopRecording(result)
                    "cancelRecording" -> {
                        cleanupRecorder(deleteFile = true)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun handleStartRecording(result: MethodChannel.Result) {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED

        if (!granted) {
            pendingStartResult?.error("CANCELLED", "Superseded by new recording request.", null)
            pendingStartResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                REQ_RECORD_AUDIO
            )
            return
        }
        beginMediaRecorder(result)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            val pending = pendingStartResult
            pendingStartResult = null
            if (pending != null) {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    beginMediaRecorder(pending)
                } else {
                    pending.error(
                        "PERMISSION_DENIED",
                        "Microphone permission denied. Allow microphone access to record symptoms.",
                        null
                    )
                }
            }
        }
    }

    private fun beginMediaRecorder(result: MethodChannel.Result) {
        cleanupRecorder(deleteFile = true)
        try {
            val file = File(cacheDir, "vitalai_voice_${System.currentTimeMillis()}.m4a")
            val mr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            mr.setAudioSource(MediaRecorder.AudioSource.MIC)
            mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            mr.setAudioSamplingRate(16000)
            mr.setAudioEncodingBitRate(64000)
            mr.setOutputFile(file.absolutePath)
            mr.prepare()
            mr.start()

            recorder = mr
            outputFile = file
            result.success(true)
        } catch (e: Exception) {
            cleanupRecorder(deleteFile = true)
            result.error("RECORD_ERROR", e.message ?: "Failed to start microphone recorder.", null)
        }
    }

    private fun handleStopRecording(result: MethodChannel.Result) {
        val mr = recorder
        val file = outputFile
        recorder = null
        outputFile = null

        if (mr == null || file == null) {
            result.success(null)
            return
        }

        try {
            mr.stop()
        } catch (_: RuntimeException) {
            // Very short recording (< 300ms) can throw RuntimeException on stop
        } finally {
            try {
                mr.release()
            } catch (_: Exception) {
            }
        }

        try {
            if (file.exists() && file.length() > 0) {
                val bytes = file.readBytes()
                file.delete()
                result.success(
                    mapOf(
                        "bytes" to bytes,
                        "filename" to "recording.m4a",
                        "mimeType" to "audio/mp4"
                    )
                )
            } else {
                file.delete()
                result.success(null)
            }
        } catch (e: Exception) {
            file.delete()
            result.error("READ_ERROR", e.message ?: "Failed to read recorded audio.", null)
        }
    }

    private fun cleanupRecorder(deleteFile: Boolean) {
        try {
            recorder?.stop()
        } catch (_: Exception) {
        }
        try {
            recorder?.release()
        } catch (_: Exception) {
        }
        recorder = null
        if (deleteFile) {
            try {
                outputFile?.delete()
            } catch (_: Exception) {
            }
        }
        outputFile = null
    }

    override fun onDestroy() {
        cleanupRecorder(deleteFile = true)
        super.onDestroy()
    }
}
