package com.xymetri.fillbill_mobile

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import android.util.Base64
import java.io.File
import java.security.MessageDigest
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal class PaymentRecoveryStorage(context: Context) {
    private val directory = File(context.noBackupFilesDir, "payment_recovery")

    fun read(scope: String): String? {
        val file = fileFor(scope)
        if (!file.baseFile.exists() && !File(file.baseFile.path + ".bak").exists()) return null
        val stored = file.readFully().toString(Charsets.UTF_8)
        val (iv, encrypted) = stored.split(':', limit = 2)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, decode(iv)))
        cipher.updateAAD(scope.toByteArray(Charsets.UTF_8))
        return cipher.doFinal(decode(encrypted)).toString(Charsets.UTF_8)
    }

    fun write(scope: String, value: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        cipher.updateAAD(scope.toByteArray(Charsets.UTF_8))
        val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val bytes = "${encode(cipher.iv)}:${encode(encrypted)}".toByteArray(Charsets.UTF_8)
        val file = fileFor(scope)
        val output = file.startWrite()
        try {
            output.write(bytes)
            output.fd.sync()
        } catch (error: Exception) {
            file.failWrite(output)
            throw error
        }
        file.finishWrite(output)
        check(file.readFully().contentEquals(bytes))
    }

    fun clear(scope: String) {
        val file = fileFor(scope)
        file.delete()
        check(!file.baseFile.exists())
    }

    private fun fileFor(scope: String): AtomicFile {
        check(directory.isDirectory || directory.mkdirs())
        val hash = MessageDigest.getInstance("SHA-256").digest(scope.toByteArray(Charsets.UTF_8))
        val name = Base64.encodeToString(hash, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
        return AtomicFile(File(directory, name))
    }

    private fun key(): SecretKey {
        val alias = "fillbill_payment_recovery_v1"
        val keystore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (keystore.getKey(alias, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(
                KeyGenParameterSpec.Builder(
                    alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
                ).setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build()
            )
        }.generateKey()
    }

    private fun encode(bytes: ByteArray): String = Base64.encodeToString(bytes, Base64.NO_WRAP)

    private fun decode(value: String): ByteArray = Base64.decode(value, Base64.NO_WRAP)
}
