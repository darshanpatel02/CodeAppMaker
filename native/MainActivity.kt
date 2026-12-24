package com.sagar.code_app

import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.*
import android.graphics.drawable.Icon
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "shortcut").setMethodCallHandler { call, result ->
            when (call.method) {
                "launchId" -> result.success(intent.getStringExtra("id"))
                "pin" -> result.success(pin(call.argument("id")!!, call.argument("name")!!, call.argument("photo")))
                else -> result.notImplemented()
            }
        }
    }

    private fun pin(id: String, name: String, photo: String?): Boolean {
        if (Build.VERSION.SDK_INT < 26) return false
        val manager = getSystemService(ShortcutManager::class.java)
        if (!manager.isRequestPinShortcutSupported) return false
        val open = Intent(this, MainActivity::class.java)
            .setAction(Intent.ACTION_VIEW)
            .putExtra("id", id)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        val src = photo?.let { BitmapFactory.decodeFile(it) }
        val icon = if (src == null) Icon.createWithResource(this, R.mipmap.ic_launcher) else {
            val out = Bitmap.createBitmap(432, 432, Bitmap.Config.ARGB_8888)
            val s = minOf(432f / src.width, 432f / src.height)
            val w = src.width * s
            val h = src.height * s
            Canvas(out).drawBitmap(src, null, RectF((432 - w) / 2, (432 - h) / 2, (432 + w) / 2, (432 + h) / 2), Paint(Paint.FILTER_BITMAP_FLAG))
            Icon.createWithBitmap(out)
        }
        val info = ShortcutInfo.Builder(this, id).setShortLabel(name).setIcon(icon).setIntent(open).build()
        return manager.requestPinShortcut(info, null)
    }
}
