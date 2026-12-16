package com.moneylending

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.Settings
import android.view.WindowManager
import androidx.documentfile.provider.DocumentFile
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.concurrent.Executors
import android.content.pm.ApplicationInfo
import android.os.Bundle
import android.os.Environment
import android.os.StatFs

/**
 * MainActivity wiring:
 * - FLAG_SECURE screen security (`com.moneylending/security`)
 * - Storage Access Framework folder backup (`com.moneylending/saf_backup`, D64, D78, B-SPIKE-1)
 * - Exact-alarm settings screen (`com.moneylending/exact_alarm`, Step 11A)
 */
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val SECURITY_CHANNEL = "com.moneylending/security"
        private const val SAF_CHANNEL = "com.moneylending/saf_backup"
        private const val EXACT_ALARM_CHANNEL = "com.moneylending/exact_alarm"
        private const val DISK_SPACE_CHANNEL = "com.moneylending/disk_space"
        private const val REQUEST_PICK_BACKUP_TREE = 9010
        private const val MONEY_LENDING_DIR = "MoneyLending"
        private const val EXTERNAL_STORAGE_AUTHORITY = "com.android.externalstorage.documents"
    }

    private var pendingFolderResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()

    private fun isReleaseBuild(): Boolean {
        return (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) == 0
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // D91: Always block screenshots and recents preview on Android release builds.
        if (isReleaseBuild()) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SECURITY_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecure" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled || isReleaseBuild()) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SAF_CHANNEL
        ).setMethodCallHandler { call, result ->
            handleSafCall(call, result)
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EXACT_ALARM_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openExactAlarmSettings" -> {
                    openExactAlarmSettings()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DISK_SPACE_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getFreeSpaceBytes" -> {
                    val targetPath = call.argument<String>("path")
                    try {
                        val dir = if (targetPath != null && File(targetPath).exists()) {
                            targetPath
                        } else {
                            filesDir.absolutePath
                        }
                        result.success(StatFs(dir).availableBytes)
                    } catch (e: Exception) {
                        result.error("DISK_SPACE_ERROR", e.message, null)
                    }
                }
                "getBackupFolderFreeSpaceBytes" -> {
                    try {
                        val extDir = Environment.getExternalStorageDirectory()
                        result.success(StatFs(extDir.absolutePath).availableBytes)
                    } catch (e: Exception) {
                        result.error("DISK_SPACE_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }

    private fun openExactAlarmSettings() {
        runOnUiThread {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                    data = Uri.parse("package:$packageName")
                }
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(intent)
            } catch (_: Exception) {
                val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(fallback)
            }
        }
    }

    private fun handleSafCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickBackupFolder" -> {
                if (pendingFolderResult != null) {
                    result.error("BUSY", "Folder picker already active", null)
                    return
                }
                pendingFolderResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                    addFlags(
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                            Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                            Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                    )
                    // D64: open the system folder picker at Documents when supported (API 26+)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val docsInitialUri = Uri.parse(
                            "content://$EXTERNAL_STORAGE_AUTHORITY/document/primary%3ADocuments"
                        )
                        putExtra(DocumentsContract.EXTRA_INITIAL_URI, docsInitialUri)
                    }
                }
                startActivityForResult(intent, REQUEST_PICK_BACKUP_TREE)
            }
            "isInsideAppData" -> {
                val uriStr = call.argument<String>("treeUri") ?: ""
                val parsed = Uri.parse(uriStr)
                val authority = parsed.authority ?: ""
                val decoded = Uri.decode(uriStr).lowercase()
                val appId = packageName.lowercase()
                val isInside = authority.lowercase().startsWith(appId) ||
                    decoded.contains("android/data/$appId") ||
                    decoded.contains("android/obb/$appId")
                result.success(isInside)
            }
            "isValidBackupFolder" -> {
                val uriStr = call.argument<String>("treeUri") ?: ""
                val parsed = Uri.parse(uriStr)
                result.success(isValidDocumentsBackupTree(parsed))
            }
            "ensureLayout" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val root = resolveMoneyLendingRoot(treeUri, createIfMissing = true)
                        ?: throw IllegalStateException("Cannot access or create MoneyLending folder")
                    for (sub in listOf("Backups", "Photos/borrowers", "Photos/ornaments")) {
                        resolveRelativeFrom(root, sub, createIfMissing = true)
                            ?: throw IllegalStateException("Cannot create subfolder: $sub")
                    }
                    runOnUiThread { result.success(null) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_LAYOUT_ERROR", e.message, null) }
                }
            }
            "listFiles" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val subfolder = call.argument<String>("subfolder") ?: ""
                    val dir = resolveSubfolder(treeUri, subfolder, createIfMissing = false)
                    val out = ArrayList<Map<String, Any>>()
                    if (dir != null && dir.isDirectory) {
                        for (child in dir.listFiles()) {
                            if (child.isFile) {
                                val name = child.name ?: continue
                                out.add(mapOf("name" to name, "sizeBytes" to child.length()))
                            }
                        }
                    }
                    runOnUiThread { result.success(out) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_LIST_ERROR", e.message, null) }
                }
            }
            "readBytes" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val subfolder = call.argument<String>("subfolder") ?: ""
                    val name = call.argument<String>("name")!!
                    val dir = resolveSubfolder(treeUri, subfolder, createIfMissing = false)
                        ?: throw IllegalStateException("Subfolder not found: $subfolder")
                    val doc = findChildFile(dir, name)
                        ?: throw IllegalStateException("File not found: $name")
                    val bytes = contentResolver.openInputStream(doc.uri)?.use { it.readBytes() }
                        ?: throw IllegalStateException("Cannot open input stream for $name")
                    runOnUiThread { result.success(bytes) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_READ_ERROR", e.message, null) }
                }
            }
            "writeBytes" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val subfolder = call.argument<String>("subfolder") ?: ""
                    val name = call.argument<String>("name")!!
                    val bytes = call.argument<ByteArray>("bytes")!!
                    val dir = resolveSubfolder(treeUri, subfolder, createIfMissing = true)
                        ?: throw IllegalStateException("Cannot create subfolder: $subfolder")
                    val targetName = findNonCollidingName(dir, name)
                    val mime = if (targetName.endsWith(".json")) "application/json" else "application/octet-stream"
                    val created = dir.createFile(mime, targetName)
                        ?: throw IllegalStateException("Cannot create SAF document: $targetName")
                    contentResolver.openOutputStream(created.uri, "wt")?.use { out ->
                        out.write(bytes)
                        out.flush()
                    } ?: throw IllegalStateException("Cannot open output stream for $targetName")
                    runOnUiThread { result.success(created.name ?: targetName) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_WRITE_ERROR", e.message, null) }
                }
            }
            "copyFromAppFile" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val subfolder = call.argument<String>("subfolder") ?: ""
                    val name = call.argument<String>("name")!!
                    val sourcePath = call.argument<String>("sourcePath")!!
                    val dir = resolveSubfolder(treeUri, subfolder, createIfMissing = true)
                        ?: throw IllegalStateException("Cannot create subfolder: $subfolder")
                    if (findChildFile(dir, name) == null) {
                        val mime = if (name.endsWith(".jpg")) "image/jpeg" else "application/octet-stream"
                        val created = dir.createFile(mime, name)
                            ?: throw IllegalStateException("Cannot create SAF document: $name")
                        FileInputStream(File(sourcePath)).use { input ->
                            contentResolver.openOutputStream(created.uri, "wt")?.use { output ->
                                val buffer = ByteArray(16 * 1024)
                                while (true) {
                                    val read = input.read(buffer)
                                    if (read <= 0) break
                                    output.write(buffer, 0, read)
                                }
                                output.flush()
                            } ?: throw IllegalStateException("Cannot open output stream")
                        }
                    }
                    runOnUiThread { result.success(null) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_COPY_ERROR", e.message, null) }
                }
            }
            "rename" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val subfolder = call.argument<String>("subfolder") ?: ""
                    val fromName = call.argument<String>("fromName")!!
                    val toName = call.argument<String>("toName")!!
                    val dir = resolveSubfolder(treeUri, subfolder, createIfMissing = false)
                        ?: throw IllegalStateException("Subfolder not found: $subfolder")
                    val doc = findChildFile(dir, fromName)
                        ?: throw IllegalStateException("Source file not found: $fromName")
                    val finalTarget = findNonCollidingName(dir, toName)
                    val renamedUri = try {
                        DocumentsContract.renameDocument(contentResolver, doc.uri, finalTarget)
                    } catch (_: Exception) {
                        null
                    }
                    if (renamedUri != null) {
                        val actualName = DocumentFile.fromSingleUri(this, renamedUri)?.name ?: finalTarget
                        runOnUiThread {
                            result.success(mapOf("finalName" to actualName, "usedFallback" to false))
                        }
                    } else {
                        // B-SPIKE-1(b) fallback: copy bytes to finalTarget directly, verify read-back, delete .part
                        val bytes = contentResolver.openInputStream(doc.uri)?.use { it.readBytes() }
                            ?: throw IllegalStateException("Cannot read source file during rename fallback")
                        val created = dir.createFile("application/json", finalTarget)
                            ?: throw IllegalStateException("Cannot create target file during fallback")
                        contentResolver.openOutputStream(created.uri, "wt")?.use { out ->
                            out.write(bytes)
                            out.flush()
                        } ?: throw IllegalStateException("Cannot open output stream during fallback")
                        val readBack = contentResolver.openInputStream(created.uri)?.use { it.readBytes() }
                        if (readBack == null || !readBack.contentEquals(bytes)) {
                            created.delete()
                            throw IllegalStateException("Rename fallback read-back verification failed")
                        }
                        doc.delete()
                        runOnUiThread {
                            result.success(mapOf("finalName" to (created.name ?: finalTarget), "usedFallback" to true))
                        }
                    }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_RENAME_ERROR", e.message, null) }
                }
            }
            "delete" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val subfolder = call.argument<String>("subfolder") ?: ""
                    val name = call.argument<String>("name")!!
                    val dir = resolveSubfolder(treeUri, subfolder, createIfMissing = false)
                    val doc = dir?.let { findChildFile(it, name) }
                    doc?.delete()
                    runOnUiThread { result.success(null) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_DELETE_ERROR", e.message, null) }
                }
            }
            "listSubfolders" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val subfolder = call.argument<String>("subfolder") ?: ""
                    val dir = resolveSubfolder(treeUri, subfolder, createIfMissing = false)
                    val out = ArrayList<String>()
                    if (dir != null && dir.isDirectory) {
                        for (child in dir.listFiles()) {
                            if (child.isDirectory) {
                                val name = child.name ?: continue
                                out.add(name)
                            }
                        }
                    }
                    runOnUiThread { result.success(out) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_LIST_DIRS_ERROR", e.message, null) }
                }
            }
            "copyToAppFile" -> ioExecutor.execute {
                try {
                    val treeUri = Uri.parse(call.argument<String>("treeUri")!!)
                    val subfolder = call.argument<String>("subfolder") ?: ""
                    val name = call.argument<String>("name")!!
                    val destPath = call.argument<String>("destPath")!!
                    val dir = resolveSubfolder(treeUri, subfolder, createIfMissing = false)
                        ?: throw IllegalStateException("Subfolder not found: $subfolder")
                    val doc = findChildFile(dir, name)
                        ?: throw IllegalStateException("File not found: $name")
                    val destFile = File(destPath)
                    destFile.parentFile?.mkdirs()
                    contentResolver.openInputStream(doc.uri)?.use { input ->
                        FileOutputStream(destFile).use { output ->
                            val buffer = ByteArray(16 * 1024)
                            while (true) {
                                val read = input.read(buffer)
                                if (read <= 0) break
                                output.write(buffer, 0, read)
                            }
                            output.flush()
                        }
                    } ?: throw IllegalStateException("Cannot open input stream for $name")
                    runOnUiThread { result.success(null) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_COPY_TO_APP_ERROR", e.message, null) }
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_PICK_BACKUP_TREE) {
            val pending = pendingFolderResult
            pendingFolderResult = null
            if (pending == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(null)
                return
            }
            val treeUri = data.data!!
            val isValid = isValidDocumentsBackupTree(treeUri)
            if (isValid) {
                val takeFlags = (
                    data.flags and
                        (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                    )
                try {
                    contentResolver.takePersistableUriPermission(
                        treeUri,
                        if (takeFlags != 0) {
                            takeFlags
                        } else {
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                        }
                    )
                } catch (_: SecurityException) {
                }
            }
            val label = "Documents/$MONEY_LENDING_DIR"
            pending.success(
                mapOf(
                    "uri" to treeUri.toString(),
                    "displayName" to label,
                    "isValidDocumentsFolder" to isValid
                )
            )
        }
    }

    /**
     * D78 / B-SPIKE-1(e): only `Documents` or `Documents/MoneyLending` on primary storage is accepted.
     */
    private fun isValidDocumentsBackupTree(treeUri: Uri): Boolean {
        if (!EXTERNAL_STORAGE_AUTHORITY.equals(treeUri.authority, ignoreCase = true)) {
            return false
        }
        val docId = try {
            DocumentsContract.getTreeDocumentId(treeUri).trimEnd('/')
        } catch (_: Exception) {
            return false
        }
        return docId.equals("primary:Documents", ignoreCase = true) ||
            docId.equals("primary:Documents/$MONEY_LENDING_DIR", ignoreCase = true)
    }

    /**
     * D64 rule: if the granted tree itself is named `MoneyLending`, use it directly;
     * otherwise find (case-insensitively) or create `MoneyLending` inside it without duplicating.
     */
    private fun resolveMoneyLendingRoot(
        treeUri: Uri,
        createIfMissing: Boolean
    ): DocumentFile? {
        val granted = DocumentFile.fromTreeUri(this, treeUri) ?: return null
        if (granted.name?.equals(MONEY_LENDING_DIR, ignoreCase = true) == true) {
            return granted
        }
        val existing = findChildDir(granted, MONEY_LENDING_DIR)
        if (existing != null) {
            return existing
        }
        return if (createIfMissing) granted.createDirectory(MONEY_LENDING_DIR) else null
    }

    private fun resolveRelativeFrom(
        root: DocumentFile,
        subfolder: String,
        createIfMissing: Boolean
    ): DocumentFile? {
        var current = root
        val trimmed = subfolder.trim().trim('/')
        if (trimmed.isEmpty()) return current
        for (segment in trimmed.split('/')) {
            if (segment.isEmpty()) continue
            val existing = findChildDir(current, segment)
            current = if (existing != null) {
                existing
            } else if (createIfMissing) {
                current.createDirectory(segment) ?: return null
            } else {
                return null
            }
        }
        return current
    }

    private fun resolveSubfolder(
        treeUri: Uri,
        subfolder: String,
        createIfMissing: Boolean
    ): DocumentFile? {
        val root = resolveMoneyLendingRoot(treeUri, createIfMissing = createIfMissing)
            ?: return null
        return resolveRelativeFrom(root, subfolder, createIfMissing = createIfMissing)
    }

    private fun findChildDir(parent: DocumentFile, name: String): DocumentFile? {
        return parent.listFiles().firstOrNull {
            it.isDirectory && it.name.equals(name, ignoreCase = true)
        }
    }

    private fun findChildFile(parent: DocumentFile, name: String): DocumentFile? {
        return parent.listFiles().firstOrNull {
            it.isFile && it.name.equals(name, ignoreCase = true)
        }
    }

    private fun findNonCollidingName(dir: DocumentFile, baseName: String): String {
        val existingLower = dir.listFiles().mapNotNull { it.name?.lowercase() }.toHashSet()
        if (!existingLower.contains(baseName.lowercase())) return baseName
        val dotIdx = baseName.lastIndexOf('.')
        val stem = if (dotIdx > 0) baseName.substring(0, dotIdx) else baseName
        val ext = if (dotIdx > 0) baseName.substring(dotIdx) else ""
        var counter = 2
        while (true) {
            val candidate = "$stem-$counter$ext"
            if (!existingLower.contains(candidate.lowercase())) return candidate
            counter++
        }
    }
}
