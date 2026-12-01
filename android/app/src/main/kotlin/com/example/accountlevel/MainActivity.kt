package com.example.accountlevel

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyPairGenerator
import java.security.KeyStore
import javax.crypto.Cipher

class MainActivity : FlutterActivity() {
    private val channelName = "accountlevel/secure_store"
    private val keyAlias = "accountlevel_backup_password_key"
    private val prefsName = "accountlevel_secure_prefs"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "read" -> {
                            val key = call.argument<String>("key")
                            if (key == null) {
                                result.error("SECURE_STORE", "key is required", null)
                            } else {
                                result.success(readValue(key))
                            }
                        }
                        "write" -> {
                            val key = call.argument<String>("key")
                            val value = call.argument<String>("value")
                            if (key == null || value == null) {
                                result.error("SECURE_STORE", "key and value are required", null)
                            } else {
                                writeValue(key, value)
                                result.success(null)
                            }
                        }
                        "delete" -> {
                            val key = call.argument<String>("key")
                            if (key == null) {
                                result.error("SECURE_STORE", "key is required", null)
                            } else {
                                deleteValue(key)
                                result.success(null)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("SECURE_STORE", e.message, null)
                }
            }
    }

    private fun keyStore(): KeyStore {
        return KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
    }

    private fun ensureKey() {
        val ks = keyStore()
        if (ks.containsAlias(keyAlias)) return
        val generator = KeyPairGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_RSA,
            "AndroidKeyStore"
        )
        val spec = KeyGenParameterSpec.Builder(
            keyAlias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setKeySize(2048)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_RSA_PKCS1)
            .build()
        generator.initialize(spec)
        generator.generateKeyPair()
    }

    private fun cipher(mode: Int): Cipher {
        ensureKey()
        val ks = keyStore()
        return Cipher.getInstance("RSA/ECB/PKCS1Padding").apply {
            if (mode == Cipher.ENCRYPT_MODE) {
                init(mode, ks.getCertificate(keyAlias).publicKey)
            } else {
                init(mode, ks.getKey(keyAlias, null))
            }
        }
    }

    private fun securePrefs() = getSharedPreferences(prefsName, Context.MODE_PRIVATE)

    private fun readValue(key: String): String? {
        val encoded = securePrefs().getString("secure_$key", null) ?: return null
        return try {
            val bytes = Base64.decode(encoded, Base64.DEFAULT)
            String(cipher(Cipher.DECRYPT_MODE).doFinal(bytes), Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }

    private fun writeValue(key: String, value: String) {
        val bytes = cipher(Cipher.ENCRYPT_MODE).doFinal(value.toByteArray(Charsets.UTF_8))
        securePrefs().edit()
            .putString("secure_$key", Base64.encodeToString(bytes, Base64.DEFAULT))
            .apply()
    }

    private fun deleteValue(key: String) {
        securePrefs().edit().remove("secure_$key").apply()
    }
}
