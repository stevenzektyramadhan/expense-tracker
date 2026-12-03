package com.kitecatat.kitecatat_mobile

import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPDATER_CHANNEL = "com.kitecatat.kitecatat_mobile/updater"
        private const val SECURE_STORAGE_CHANNEL = "com.kitecatat.kitecatat_mobile/secure_storage"
        private const val ANDROID_KEYSTORE = "AndroidKeyStore"
        private const val KEY_ALIAS = "kitecatat_session_master_key"
        private const val SECURE_PREFS_NAME = "kitecatat_secure_storage"
        private const val AES_GCM_TRANSFORMATION = "AES/GCM/NoPadding"
        private const val GCM_IV_LENGTH_BYTES = 12
        private const val GCM_TAG_LENGTH_BITS = 128
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        configureUpdaterChannel(flutterEngine)
        configureSecureStorageChannel(flutterEngine)
    }

    private fun configureUpdaterChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppVersion" -> {
                        try {
                            val packageInfo = getInstalledPackageInfo(0)
                            result.success(
                                mapOf(
                                    "versionName" to (packageInfo.versionName ?: "1.0.0"),
                                    "versionCode" to PackageInfoCompat.getLongVersionCode(packageInfo).toInt()
                                )
                            )
                        } catch (e: Exception) {
                            result.error("VERSION_ERROR", "Gagal membaca versi aplikasi.", null)
                        }
                    }

                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        val expectedSha256 = call.argument<String>("expectedSha256")?.trim()?.lowercase()
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_PATH", "Path file APK wajib diisi.", null)
                            return@setMethodCallHandler
                        }

                        val updatesDir = File(cacheDir, "updates").canonicalFile
                        val apkFile = File(filePath).canonicalFile
                        val isInsideUpdatesDir = apkFile.path.startsWith(updatesDir.path + File.separator)
                        if (!isInsideUpdatesDir || !apkFile.exists() || !apkFile.isFile) {
                            result.error("INVALID_PATH", "File APK tidak valid atau tidak ditemukan.", null)
                            return@setMethodCallHandler
                        }

                        if (!expectedSha256.isNullOrEmpty()) {
                            val actualSha256 = computeFileSha256(apkFile)
                            if (!actualSha256.equals(expectedSha256, ignoreCase = true)) {
                                apkFile.delete()
                                result.error(
                                    "CHECKSUM_MISMATCH",
                                    "Integritas file APK tidak valid (SHA-256 tidak cocok).",
                                    null
                                )
                                return@setMethodCallHandler
                            }
                        }

                        val signatureError = verifyApkIdentityAndSignature(apkFile)
                        if (signatureError != null) {
                            apkFile.delete()
                            result.error("SIGNATURE_MISMATCH", signatureError, null)
                            return@setMethodCallHandler
                        }

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val settingsIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(settingsIntent)
                            result.success("needs_permission")
                            return@setMethodCallHandler
                        }

                        try {
                            val apkUri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                apkFile
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(apkUri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(installIntent)
                            result.success("launched")
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", "Gagal membuka installer APK.", null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun configureSecureStorageChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SECURE_STORAGE_CHANNEL)
            .setMethodCallHandler { call, result ->
                val prefs = getSharedPreferences(SECURE_PREFS_NAME, Context.MODE_PRIVATE)
                val key = call.argument<String>("key")
                if (key.isNullOrBlank()) {
                    result.error("INVALID_KEY", "Storage key is required.", null)
                    return@setMethodCallHandler
                }

                try {
                    when (call.method) {
                        "containsKey" -> {
                            result.success(prefs.contains(key))
                        }

                        "read" -> {
                            val encoded = prefs.getString(key, null)
                            if (encoded == null) {
                                result.success(null)
                            } else {
                                result.success(decryptString(encoded))
                            }
                        }

                        "write" -> {
                            val value = call.argument<String>("value")
                            if (value == null) {
                                prefs.edit().remove(key).apply()
                            } else {
                                prefs.edit().putString(key, encryptString(value)).apply()
                            }
                            result.success(null)
                        }

                        "delete" -> {
                            prefs.edit().remove(key).apply()
                            result.success(null)
                        }

                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    if (call.method == "read") {
                        // Corrupted or invalidated keystore entry: clear and force clean re-login.
                        prefs.edit().remove(key).apply()
                        result.success(null)
                    } else {
                        result.error("STORAGE_ERROR", "Secure storage operation failed.", null)
                    }
                }
            }
    }

    private fun getInstalledPackageInfo(flags: Int): PackageInfo {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageInfo(
                packageName,
                PackageManager.PackageInfoFlags.of(flags.toLong())
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, flags)
        }
    }

    private fun verifyApkIdentityAndSignature(apkFile: File): String? {
        val sigFlag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }

        val archiveInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageArchiveInfo(
                apkFile.absolutePath,
                PackageManager.PackageInfoFlags.of(sigFlag.toLong())
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageArchiveInfo(apkFile.absolutePath, sigFlag)
        } ?: return "File APK tidak dapat dibaca atau rusak."

        if (archiveInfo.packageName != packageName) {
            return "Package ID APK tidak cocok dengan aplikasi ini."
        }

        val installedInfo = getInstalledPackageInfo(sigFlag)
        val installedDigests = extractSignerDigests(installedInfo)
        val archiveDigests = extractSignerDigests(archiveInfo)

        if (installedDigests.isEmpty() || archiveDigests.isEmpty()) {
            return "Sertifikat penanda tangan APK tidak ditemukan."
        }

        val hasMatchingSigner = archiveDigests.any { it in installedDigests }
        if (!hasMatchingSigner) {
            return "Tanda tangan digital APK tidak cocok dengan aplikasi terpasang."
        }

        return null
    }

    private fun extractSignerDigests(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val signingInfo = info.signingInfo ?: return emptySet()
            if (signingInfo.hasMultipleSigners()) {
                signingInfo.apkContentsSigners
            } else {
                signingInfo.signingCertificateHistory
            }
        } else {
            @Suppress("DEPRECATION")
            info.signatures
        } ?: return emptySet()

        val md = MessageDigest.getInstance("SHA-256")
        return signatures.map { sig ->
            md.reset()
            md.digest(sig.toByteArray()).joinToString("") { "%02x".format(it) }
        }.toSet()
    }

    private fun computeFileSha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        FileInputStream(file).use { input ->
            val buffer = ByteArray(8192)
            var bytesRead = input.read(buffer)
            while (bytesRead != -1) {
                digest.update(buffer, 0, bytesRead)
                bytesRead = input.read(buffer)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private fun getOrCreateSecretKey(): SecretKey {
        val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        val existingKey = keyStore.getKey(KEY_ALIAS, null) as? SecretKey
        if (existingKey != null) {
            return existingKey
        }

        val keyGenerator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            ANDROID_KEYSTORE
        )
        val spec = KeyGenParameterSpec.Builder(
            KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        keyGenerator.init(spec)
        return keyGenerator.generateKey()
    }

    private fun encryptString(plaintext: String): String {
        val cipher = Cipher.getInstance(AES_GCM_TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateSecretKey())
        val iv = cipher.iv
        val ciphertext = cipher.doFinal(plaintext.toByteArray(Charsets.UTF_8))
        val combined = ByteArray(iv.size + ciphertext.size)
        System.arraycopy(iv, 0, combined, 0, iv.size)
        System.arraycopy(ciphertext, 0, combined, iv.size, ciphertext.size)
        return Base64.encodeToString(combined, Base64.NO_WRAP)
    }

    private fun decryptString(encoded: String): String {
        val combined = Base64.decode(encoded, Base64.NO_WRAP)
        require(combined.size > GCM_IV_LENGTH_BYTES) { "Invalid ciphertext" }
        val iv = combined.copyOfRange(0, GCM_IV_LENGTH_BYTES)
        val ciphertext = combined.copyOfRange(GCM_IV_LENGTH_BYTES, combined.size)
        val cipher = Cipher.getInstance(AES_GCM_TRANSFORMATION)
        val spec = GCMParameterSpec(GCM_TAG_LENGTH_BITS, iv)
        cipher.init(Cipher.DECRYPT_MODE, getOrCreateSecretKey(), spec)
        val plaintext = cipher.doFinal(ciphertext)
        return String(plaintext, Charsets.UTF_8)
    }
}
