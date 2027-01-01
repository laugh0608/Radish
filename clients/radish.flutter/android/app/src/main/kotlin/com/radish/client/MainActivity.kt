package com.radish.client

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val callbacks = PendingAuthCallbacks()
    private var authChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 旧会话、授权尝试和论坛入口没有实例归属。保留原文件，不再注册读写通道。
        receiveCallback(intent)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUTH_FLOW_CHANNEL)
        authChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "openAuthorizeUrl" -> {
                    val rawUrl = call.arguments as? String
                    if (rawUrl.isNullOrBlank()) {
                        result.error("invalid_url", "Authorize URL must be a non-empty string.", null)
                        return@setMethodCallHandler
                    }

                    openExternalUrl(rawUrl)
                    result.success(null)
                }
                "openLogoutUrl" -> {
                    val rawUrl = call.arguments as? String
                    if (rawUrl.isNullOrBlank()) {
                        result.error("invalid_url", "Logout URL must be a non-empty string.", null)
                        return@setMethodCallHandler
                    }

                    openExternalUrl(rawUrl)
                    result.success(null)
                }
                "takePendingCallback" -> {
                    result.success(callbacks.take())
                    if (callbacks.hasPending) {
                        channel.invokeMethod("callbackAvailable", null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_LIFECYCLE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "moveTaskToBack" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        authChannel?.setMethodCallHandler(null)
        authChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (receiveCallback(intent)) {
            authChannel?.invokeMethod("callbackAvailable", null)
        }
    }

    private fun receiveCallback(intent: Intent?): Boolean {
        if (intent?.action != Intent.ACTION_VIEW) return false
        val uri = intent.data ?: return false
        // 由原生通道单次交付，避免 Activity 重建从同一 Intent 再取授权码。
        intent.data = null
        return callbacks.receive(uri.toString())
    }

    private fun openExternalUrl(rawUrl: String) {
        val uri = Uri.parse(rawUrl)
        val intent = Intent(Intent.ACTION_VIEW, uri).apply {
            addCategory(Intent.CATEGORY_BROWSABLE)
        }
        startActivity(intent)
    }

    companion object {
        private const val AUTH_FLOW_CHANNEL = "radish.flutter/native_auth"
        private const val APP_LIFECYCLE_CHANNEL = "radish.flutter/app_lifecycle"
    }
}
