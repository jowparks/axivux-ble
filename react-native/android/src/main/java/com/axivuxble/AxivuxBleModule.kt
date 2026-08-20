package com.axivuxble

import android.Manifest
import android.annotation.SuppressLint
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.bridge.ReadableArray

@SuppressLint("MissingPermission")
class AxivuxBleModule(reactContext: ReactApplicationContext) :
    ReactContextBaseJavaModule(reactContext) {

    private val broadcaster by lazy { ToyBroadcaster(reactApplicationContext) }

    private var head: List<String> = ToyBroadcaster.HEAD
    private var tail: List<String> = ToyBroadcaster.TAIL
    private var commands: List<Pair<String, String>> = ToyBroadcaster.COMMANDS

    override fun getName() = "AxivuxBle"

    private fun hasPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return ContextCompat.checkSelfPermission(
            reactApplicationContext,
            Manifest.permission.BLUETOOTH_ADVERTISE,
        ) == PackageManager.PERMISSION_GRANTED
    }

    @ReactMethod
    fun isSupported(promise: Promise) {
        promise.resolve(broadcaster.isSupported && hasPermission())
    }

    @ReactMethod
    fun send(index: Int, durationMs: Double, promise: Promise) {
        val entry = commands.getOrNull(index)
            ?: return promise.reject("bad_index", "No command at index $index")
        if (!hasPermission()) return promise.reject("no_permission", "BLUETOOTH_ADVERTISE not granted")
        applyConstants()
        promise.resolve(broadcaster.sendRaw(entry.first, entry.second, durationMs.toLong()))
    }

    @ReactMethod
    fun sendRaw(command: String, checksum: String, durationMs: Double, promise: Promise) {
        if (!hasPermission()) return promise.reject("no_permission", "BLUETOOTH_ADVERTISE not granted")
        applyConstants()
        promise.resolve(broadcaster.sendRaw(command, checksum, durationMs.toLong()))
    }

    @ReactMethod
    fun hold(index: Int, intervalMs: Double, promise: Promise) {
        val entry = commands.getOrNull(index)
            ?: return promise.reject("bad_index", "No command at index $index")
        if (!hasPermission()) return promise.reject("no_permission", "BLUETOOTH_ADVERTISE not granted")
        applyConstants()
        broadcaster.holdRaw(entry.first, entry.second, intervalMs.toLong())
        promise.resolve(true)
    }

    @ReactMethod
    fun stop(promise: Promise) {
        broadcaster.stop()
        promise.resolve(true)
    }

    @ReactMethod
    fun setConstants(newHead: ReadableArray, newTail: ReadableArray, newCommands: ReadableArray, promise: Promise) {
        head = (0 until newHead.size()).mapNotNull { newHead.getString(it) }
        tail = (0 until newTail.size()).mapNotNull { newTail.getString(it) }
        commands = (0 until newCommands.size()).mapNotNull { i ->
            newCommands.getArray(i)?.let { pair ->
                val a = pair.getString(0); val b = pair.getString(1)
                if (a != null && b != null) a to b else null
            }
        }
        applyConstants()
        promise.resolve(true)
    }

    @ReactMethod
    fun getConstants(promise: Promise) {
        val map = Arguments.createMap()
        map.putArray("head", Arguments.fromList(head))
        map.putArray("tail", Arguments.fromList(tail))
        val cmds = Arguments.createArray()
        commands.forEach { (a, b) ->
            val pair = Arguments.createArray()
            pair.pushString(a); pair.pushString(b)
            cmds.pushArray(pair)
        }
        map.putArray("commands", cmds)
        promise.resolve(map)
    }

    private fun applyConstants() {
        broadcaster.head = head
        broadcaster.tail = tail
    }
}
