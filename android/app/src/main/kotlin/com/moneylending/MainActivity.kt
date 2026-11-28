package com.moneylending

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.view.WindowManager
import androidx.documentfile.provider.DocumentFile
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.util.concurrent.Executors

/**
 * MainActivity wiring window screenshot/Recents security (FLAG_SECURE) and
 * Storage Access Framework (SAF) folder backup operations (B-SPIKE-1, R63-7).
 */
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val SECURITY_CHANNEL = "com.moneylending/security"
        private const val SAF_CHANNEL = "com.moneylending/saf_backup"
        private const val REQUEST_PICK_BACKUP_TREE = 9010
    }

    private var pendingFolderResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()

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
                        if (enabled) {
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
                }
                startActivityForResult(intent, REQUEST_PICK_BACKUP_TREE)
            }
            "isInsideAppData" -> {
                val uriStr = call.argument<String>("treeUri") ?: ""
                val authority = Uri.parse(uriStr).authority ?: ""
                val appId = packageName
                result.success(authority.startsWith(appId))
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
                    val doc = dir.findFile(name)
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
                    if (dir.findFile(name) == null) {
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
                    val doc = dir.findFile(fromName)
                        ?: throw IllegalStateException("Source file not found: $fromName")
                    val finalTarget = findNonCollidingName(dir, toName)
                    val renamed = try {
                        DocumentsContract.renameDocument(contentResolver, doc.uri, finalTarget) != null || doc.renameTo(finalTarget)
                    } catch (_: Exception) {
                        false
                    }
                    if (renamed) {
                        runOnUiThread {
                            result.success(mapOf("finalName" to finalTarget, "usedFallback" to false))
                        }
                    } else {
                        // R63-7(b) fallback: copy bytes to finalTarget directly, verify read-back, delete .part
                        val bytes = contentResolver.openInputStream(doc.uri)?.use { it.readBytes() }
                            ?: throw IllegalStateException("Cannot read source file during rename fallback")
                        val created = dir.createFile("application/json", finalTarget)
                            ?: throw IllegalStateException("Cannot create target file during fallback")
                        contentResolver.openOutputStream(created.uri, "wt")?.use { out ->
                            out.write(bytes)
                            out.flush()
                        }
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
                    val doc = dir?.findFile(name)
                    doc?.delete()
                    runOnUiThread { result.success(null) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("SAF_DELETE_ERROR", e.message, null) }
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
            val takeFlags = (
                data.flags and
                    (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                )
            try {
                contentResolver.takePersistableUriPermission(
                    treeUri,
                    if (takeFlags != 0) takeFlags else (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                )
            } catch (_: SecurityException) {
            }
            val doc = DocumentFile.fromTreeUri(this, treeUri)
            val label = doc?.name ?: treeUri.lastPathSegment ?: "Backup folder"
            pending.success(mapOf("uri" to treeUri.toString(), "displayName" to label))
        }
    }

    private fun resolveSubfolder(
        treeUri: Uri,
        subfolder: String,
        createIfMissing: Boolean
    ): DocumentFile? {
        var current = DocumentFile.fromTreeUri(this, treeUri) ?: return null
        val trimmed = subfolder.trim().trim('/')
        if (trimmed.isEmpty()) return current
        for (segment in trimmed.split('/')) {
            if (segment.isEmpty()) continue
            val existing = current.findFile(segment)
            current = if (existing != null && existing.isDirectory) {
                existing
            } else if (createIfMissing) {
                current.createDirectory(segment) ?: return null
            } else {
                return null
            }
        }
        return current
    }

    private fun findNonCollidingName(dir: DocumentFile, baseName: String): String {
        if (dir.findFile(baseName) == null) return baseName
        val dotIdx = baseName.lastIndexOf('.')
        val stem = if (dotIdx > 0) baseName.substring(0, dotIdx) else baseName
        val ext = if (dotIdx > 0) baseName.substring(dotIdx) else ""
        var counter = 2
        while (true) {
            val candidate = "$stem-$counter$ext"
            if (dir.findFile(candidate) == null) return candidate
            counter++
        }
    }
}
