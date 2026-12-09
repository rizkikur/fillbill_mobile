package com.xymetri.fillbill_mobile

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.ContactsContract.CommonDataKinds.Phone
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterFragmentActivity() {
    private var contactResult: MethodChannel.Result? = null

    private val contactPicker = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { response ->
        val result = contactResult ?: return@registerForActivityResult
        contactResult = null
        if (response.resultCode != Activity.RESULT_OK) {
            result.success(null)
            return@registerForActivityResult
        }

        try {
            val uri = response.data?.data
            val number = uri?.let {
                contentResolver.query(it, arrayOf(Phone.NUMBER), null, null, null)?.use { cursor ->
                    if (cursor.moveToFirst()) cursor.getString(0) else null
                }
            }
            if (number.isNullOrBlank()) {
                result.error("MISSING_PHONE", null, null)
            } else {
                result.success(number)
            }
        } catch (_: RuntimeException) {
            result.error("CONTACT_UNAVAILABLE", null, null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "fillbill/contact_picker").setMethodCallHandler { call, result ->
            when {
                call.method != "pickPhoneNumber" -> result.notImplemented()
                contactResult != null -> result.error("CONTACT_PICKER_BUSY", null, null)
                else -> {
                    contactResult = result
                    try {
                        contactPicker.launch(Intent(Intent.ACTION_PICK).setType(Phone.CONTENT_TYPE))
                    } catch (_: ActivityNotFoundException) {
                        contactResult = null
                        result.error("CONTACT_UNAVAILABLE", null, null)
                    }
                }
            }
        }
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
