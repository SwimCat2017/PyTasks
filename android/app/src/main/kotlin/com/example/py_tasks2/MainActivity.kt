package com.example.py_tasks2

import android.content.ActivityNotFoundException
import android.content.Intent
import android.media.Ringtone
import android.media.RingtoneManager
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var alertRingtone: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Звук завершения таймера задачи: на Android SystemSoundType.alert
        // не поддержан, поэтому играем системный звук уведомления.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "py_tasks2/timer_alert"
        ).setMethodCallHandler { call, result ->
            if (call.method == "play") {
                playSystemAlert()
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        // Открытие файла программой, назначенной в системе по умолчанию.
        // Путь — полный (алиасы разрешает Dart-сторона).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "py_tasks2/file_open"
        ).setMethodCallHandler { call, result ->
            if (call.method == "open") {
                val path = call.argument<String>("path")
                if (path.isNullOrEmpty()) {
                    result.error("not_found", "Пустой путь", null)
                } else {
                    openFileExternally(path, result)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    /**
     * Открыть файл приложением системы по умолчанию (ACTION_VIEW).
     * Файл отдаётся как content:// через FileProvider: прямой file://
     * с Android 7 запрещён (FileUriExposedException). Новых разрешений
     * и зависимостей не нужно — FileProvider входит в androidx.core,
     * которую подключает Flutter-embedding.
     */
    private fun openFileExternally(path: String, result: MethodChannel.Result) {
        try {
            val file = File(path)
            if (!file.exists()) {
                result.error("not_found", "Файл не найден", null)
                return
            }
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mimeOf(file.name))
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(intent)
            result.success(null)
        } catch (error: ActivityNotFoundException) {
            result.error("no_handler", "Нет приложения для этого типа файлов", null)
        } catch (error: SecurityException) {
            result.error("access_denied", "Нет доступа к файлу", null)
        } catch (error: Exception) {
            result.error("other", error.message, null)
        }
    }

    // MIME по расширению; не опознан — «*/*»: пусть решает система. 
    private fun mimeOf(name: String): String {
        val ext = name.substringAfterLast('.', "").lowercase()
        if (ext.isEmpty()) {
            return "*/*"
        }
        return MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
    }    

    /// Стандартный системный звук уведомления, один раз. Файл берётся из
    /// настроек системы, разрешений не требует.
    private fun playSystemAlert() {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                ?: return
            alertRingtone?.stop()
            alertRingtone = RingtoneManager.getRingtone(applicationContext, uri)
            alertRingtone?.play()
        } catch (error: Exception) {
            // Звука нет — завершение отсчёта всё равно работает.
        }
    }
}
