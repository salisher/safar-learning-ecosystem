package org.mediatiz.safar.safar

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQ_RECORD_AUDIO = 4205
        private const val SAMPLE_RATE_HZ = 16000
    }

    private var wordPlayer: MediaPlayer? = null
    private var wordResult: MethodChannel.Result? = null

    private var clipPlayer: MediaPlayer? = null
    private var clipPlayResult: MethodChannel.Result? = null
    private var clipPlayTempFile: File? = null

    private var pendingPermResult: MethodChannel.Result? = null
    private var audioRecord: AudioRecord? = null
    private var recordThread: Thread? = null
    private val isRecording = AtomicBoolean(false)
    private var pcmBuffer = ByteArrayOutputStream()
    private var recordStartedAtMs: Long = 0L

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safar/word_audio")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        val path = call.arguments as String
                        val asset = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(path)
                        playWord(asset, result)
                    }
                    "stop" -> {
                        finishWord()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safar/audio_capture")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> requestMicPermission(result)
                    "startRecording" -> startRecording(result)
                    "stopRecording" -> stopRecording(result)
                    "playClip" -> {
                        val bytes = call.arguments as? ByteArray
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("audio", "Empty audio clip", null)
                        } else {
                            playClip(bytes, result)
                        }
                    }
                    "stopPlayback" -> {
                        finishClipPlayback()
                        result.success(null)
                    }
                    "discardClip" -> {
                        val tempPath = call.arguments as? String
                        if (!tempPath.isNullOrBlank()) {
                            runCatching { File(tempPath).delete() }
                        }
                        finishClipPlayback()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestMicPermission(result: MethodChannel.Result) {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        pendingPermResult?.success(false)
        pendingPermResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            REQ_RECORD_AUDIO
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val cb = pendingPermResult
            pendingPermResult = null
            cb?.success(granted)
        }
    }

    private fun startRecording(result: MethodChannel.Result) {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            result.error("permission_denied", "Microphone permission not granted", null)
            return
        }
        if (isRecording.get()) {
            result.success(null)
            return
        }
        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE_HZ,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        if (minBuf <= 0) {
            result.error("audio", "Audio recording unavailable", null)
            return
        }
        try {
            val recorder = AudioRecord(
                MediaRecorder.AudioSource.MIC,
                SAMPLE_RATE_HZ,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                minBuf * 2
            )
            if (recorder.state != AudioRecord.STATE_INITIALIZED) {
                recorder.release()
                result.error("audio", "Could not initialize microphone", null)
                return
            }
            pcmBuffer = ByteArrayOutputStream()
            audioRecord = recorder
            isRecording.set(true)
            recordStartedAtMs = System.currentTimeMillis()
            recorder.startRecording()
            recordThread = Thread {
                val chunk = ByteArray(minBuf)
                while (isRecording.get()) {
                    val read = recorder.read(chunk, 0, chunk.size)
                    if (read > 0) {
                        synchronized(pcmBuffer) {
                            pcmBuffer.write(chunk, 0, read)
                        }
                    }
                }
            }.also { it.start() }
            result.success(null)
        } catch (error: Exception) {
            cleanupRecorder()
            result.error("audio", "Could not start recording", null)
        }
    }

    private fun stopRecording(result: MethodChannel.Result) {
        if (!isRecording.getAndSet(false)) {
            result.error("audio", "Not currently recording", null)
            return
        }
        val durationMs = (System.currentTimeMillis() - recordStartedAtMs).coerceAtLeast(100L).toInt()
        try {
            recordThread?.join(1500)
        } catch (_: InterruptedException) {
        }
        recordThread = null
        val recorder = audioRecord
        audioRecord = null
        runCatching { recorder?.stop() }
        runCatching { recorder?.release() }

        val pcmBytes = synchronized(pcmBuffer) { pcmBuffer.toByteArray() }
        pcmBuffer = ByteArrayOutputStream()
        if (pcmBytes.isEmpty()) {
            result.error("audio", "No audio captured", null)
            return
        }
        val wavBytes = buildWav16kMono(pcmBytes)
        val tempFile = File(cacheDir, "safar_clip_${UUID.randomUUID()}.wav")
        runCatching { FileOutputStream(tempFile).use { it.write(wavBytes) } }
        result.success(
            mapOf(
                "bytes" to wavBytes,
                "durationMs" to durationMs,
                "tempPath" to tempFile.absolutePath,
            )
        )
    }

    private fun buildWav16kMono(pcm: ByteArray): ByteArray {
        val totalDataLen = pcm.size + 36
        val byteRate = SAMPLE_RATE_HZ * 2
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray(Charsets.US_ASCII))
        header.putInt(totalDataLen)
        header.put("WAVE".toByteArray(Charsets.US_ASCII))
        header.put("fmt ".toByteArray(Charsets.US_ASCII))
        header.putInt(16)
        header.putShort(1) // PCM
        header.putShort(1) // Mono
        header.putInt(SAMPLE_RATE_HZ)
        header.putInt(byteRate)
        header.putShort(2) // Block align
        header.putShort(16) // Bits per sample
        header.put("data".toByteArray(Charsets.US_ASCII))
        header.putInt(pcm.size)
        return header.array() + pcm
    }

    private fun cleanupRecorder() {
        isRecording.set(false)
        runCatching { recordThread?.join(500) }
        recordThread = null
        runCatching { audioRecord?.stop() }
        runCatching { audioRecord?.release() }
        audioRecord = null
    }

    private fun playClip(bytes: ByteArray, result: MethodChannel.Result) {
        finishClipPlayback()
        clipPlayResult = result
        try {
            val temp = File(cacheDir, "safar_play_${UUID.randomUUID()}.wav")
            FileOutputStream(temp).use { it.write(bytes) }
            clipPlayTempFile = temp
            val player = MediaPlayer()
            clipPlayer = player
            player.setDataSource(temp.absolutePath)
            player.setOnCompletionListener { finishClipPlayback() }
            player.setOnErrorListener { _, _, _ ->
                finishClipPlayback("Audio playback unavailable")
                true
            }
            player.setOnPreparedListener { it.start() }
            player.prepareAsync()
        } catch (_: Exception) {
            finishClipPlayback("Audio playback unavailable")
        }
    }

    private fun finishClipPlayback(error: String? = null) {
        runCatching { clipPlayer?.release() }
        clipPlayer = null
        clipPlayTempFile?.let { runCatching { it.delete() } }
        clipPlayTempFile = null
        val cb = clipPlayResult
        clipPlayResult = null
        if (error == null) cb?.success(null) else cb?.error("audio", error, null)
    }

    private fun playWord(asset: String, result: MethodChannel.Result) {
        finishWord()
        wordResult = result
        try {
            val player = MediaPlayer()
            wordPlayer = player
            assets.openFd(asset).use { file ->
                player.setDataSource(file.fileDescriptor, file.startOffset, file.length)
            }
            player.setOnCompletionListener { finishWord() }
            player.setOnErrorListener { _, _, _ ->
                finishWord("Audio unavailable")
                true
            }
            player.setOnPreparedListener { it.start() }
            player.prepareAsync()
        } catch (error: Exception) {
            finishWord("Audio unavailable")
        }
    }

    private fun finishWord(error: String? = null) {
        wordPlayer?.release()
        wordPlayer = null
        val result = wordResult
        wordResult = null
        if (error == null) result?.success(null) else result?.error("audio", error, null)
    }

    override fun onDestroy() {
        cleanupRecorder()
        finishClipPlayback()
        finishWord()
        super.onDestroy()
    }
}
