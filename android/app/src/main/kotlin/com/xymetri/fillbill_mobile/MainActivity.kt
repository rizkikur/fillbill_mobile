package com.xymetri.fillbill_mobile

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val storage = PaymentRecoveryStorage(applicationContext)
        MethodChannel(
            messenger,
            "fillbill/payment_recovery",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler { call, result ->
            val scope = call.argument<String>("scope")
            if (scope.isNullOrBlank()) {
                result.error("INVALID_SCOPE", "Invalid payment recovery scope.", null)
                return@setMethodCallHandler
            }

            try {
                when (call.method) {
                    "read" -> result.success(storage.read(scope))
                    "write" -> {
                        storage.write(scope, requireNotNull(call.argument<String>("value")))
                        result.success(null)
                    }
                    "clear" -> {
                        storage.clear(scope)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("PAYMENT_STORAGE_ERROR", "Payment recovery storage failed.", null)
            }
        }
    }
}
