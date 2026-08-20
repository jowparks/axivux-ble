package com.axivuxble

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.ParcelUuid
import androidx.annotation.RequiresPermission
import java.util.UUID

/**
 * Standalone Android driver for AXIVUX / LoveSpouse-family BLE toys.
 *
 * The toy is controlled by BLE *advertisements*, not by a GATT connection. Android can send
 * the command packet two different ways and this class supports both:
 *
 *  - [Encoding.SERVICE_UUID]     13 x 16-bit service UUIDs. Identical on-air bytes to what the
 *                                iOS app emits, so the command table is shared with iOS.
 *  - [Encoding.MANUFACTURER]     manufacturer-specific data, company ID 0xFFF0. What the stock
 *                                Android vendor app uses. Different command table.
 *
 * See docs/protocol.md for the packet format.
 *
 * Requires BLUETOOTH_ADVERTISE (API 31+) or BLUETOOTH_ADMIN (below 31).
 */
class ToyBroadcaster(context: Context) {

    enum class Encoding { SERVICE_UUID, MANUFACTURER }

    companion object {
        private const val BASE_UUID_FORMAT = "0000%s-0000-1000-8000-00805F9B34FB"

        /** Company ID used by the manufacturer-data encoding. */
        const val COMPANY_ID = 0xFFF0

        /**
         * Service-UUID encoding. Constant for one physical unit — capture your own with
         * tools/sniff_ads.py.
         */
        val HEAD = listOf("08F9", "B349", "EEBE", "5ACC", "93C7")
        val TAIL = listOf("0F0E", "1110", "1312", "1514", "1716", "1918")

        /**
         * (command, checksum) pairs, service-UUID encoding.
         *
         * **Ordered weakest to strongest**, ranked by hand against one physical unit — index 0
         * is the lowest setting and index 9 the highest. This is not the capture order, which
         * was arbitrary; the trailing comments give the old index. See docs/protocol.md.
         *
         * Shared with the iOS implementation — same bytes on air, same order.
         */
        val COMMANDS: List<Pair<String, String>> = listOf(
            "0ABD" to "6909",  // was #9
            "0AB9" to "0E69",  // was #4
            "0AB7" to "9479",  // was #3
            "0AB2" to "EAC1",  // was #2
            "0AA8" to "8220",  // was #1
            "0AAC" to "E540",  // was #0
            "0AAF" to "CF28",  // was #5
            "0AAD" to "FC98",  // was #8
            "0A99" to "2D5A",  // was #6
            "0A8C" to "C673",  // was #7
        )

        /**
         * Full 14-byte payloads for the manufacturer-data encoding, captured from the stock
         * Android vendor app. Note this table is NOT index-aligned with [COMMANDS] — the two
         * captures were taken separately and neither is labelled.
         */
        val MANUFACTURER_PAYLOADS: List<String> = listOf(
            "6DB6435E87DB4FF74C1ADAB88EC4",
            "6DB6435E87DB4FF74C1AE3B834A5",
            "6DB6435E87DB4FF74C1AE9B84458",
            "6DB6435E87DB4FF74C1AEEB84C15",
            "6DB6435E87DB4FF74C1AF0B8CD1A",
            "6DB6435E87DB4FF74C1AF2B87D29",
            "6DB6435E87DB4FF74C1AF4B8AD7D",
            "6DB6435E87DB4FF74C1AF7B8C557",
            "6DB6435E87DB4FF74C1AF6B81D4E",
            "6DB6435E87DB4FF74C1AF9B8D5CD",
            "6DB6435E87DB4FF74C1AF3B8A530",
            "6DB6435E87DB4FF74C1AFDB8B5AA",
            "6DB6435E87DB4FF74C1AFCB86DB3",
            "6DB6435E87DB4FF74C1AFFB80599",
            "6DB6435E87DB4FF74C1DFEB8D80C",
        )

        private fun shortUuid(hex: String): ParcelUuid =
            ParcelUuid(UUID.fromString(BASE_UUID_FORMAT.format(hex.uppercase())))

        private fun hexToBytes(hex: String): ByteArray =
            hex.chunked(2).map { it.toInt(16).toByte() }.toByteArray()
    }

    /** Overridable per-unit constants. Defaults to the captured values above. */
    var head: List<String> = HEAD
    var tail: List<String> = TAIL

    private val advertiser: BluetoothLeAdvertiser? =
        (context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)
            ?.adapter?.bluetoothLeAdvertiser

    private val handler = Handler(Looper.getMainLooper())
    private var stopRunnable: Runnable? = null
    private var repeatRunnable: Runnable? = null
    private var activeCallback: AdvertiseCallback? = null

    /** True when BLE advertising is available on this device. */
    val isSupported: Boolean get() = advertiser != null

    private val settings: AdvertiseSettings = AdvertiseSettings.Builder()
        .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
        .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_HIGH)
        .setConnectable(false)
        .setTimeout(0)
        .build()

    /**
     * Broadcast a command by index.
     *
     * @param index    0-based index into [COMMANDS] (service-UUID) or
     *                 [MANUFACTURER_PAYLOADS] (manufacturer encoding). [COMMANDS] is sorted
     *                 by intensity: 0 is the weakest setting, 9 the strongest.
     * @param durationMs how long to keep the advertisement up; 0 means leave it up.
     */
    @RequiresPermission(Manifest.permission.BLUETOOTH_ADVERTISE)
    fun send(
        index: Int,
        encoding: Encoding = Encoding.SERVICE_UUID,
        durationMs: Long = 250L,
    ): Boolean {
        val data = when (encoding) {
            Encoding.SERVICE_UUID -> {
                val entry = COMMANDS.getOrNull(index) ?: return false
                buildServiceUuidData(entry.first, entry.second)
            }
            Encoding.MANUFACTURER -> {
                val payload = MANUFACTURER_PAYLOADS.getOrNull(index) ?: return false
                buildManufacturerData(hexToBytes(payload))
            }
        }
        return advertise(data, durationMs)
    }

    /** Broadcast an arbitrary (command, checksum) pair in the service-UUID encoding. */
    @RequiresPermission(Manifest.permission.BLUETOOTH_ADVERTISE)
    fun sendRaw(command: String, checksum: String, durationMs: Long = 250L): Boolean =
        advertise(buildServiceUuidData(command, checksum), durationMs)

    /** Broadcast an arbitrary 14-byte payload in the manufacturer-data encoding. */
    @RequiresPermission(Manifest.permission.BLUETOOTH_ADVERTISE)
    fun sendRawManufacturer(payloadHex: String, durationMs: Long = 250L): Boolean =
        advertise(buildManufacturerData(hexToBytes(payloadHex)), durationMs)

    /** Hold a command by re-broadcasting on an interval, the way the vendor app does. */
    @RequiresPermission(Manifest.permission.BLUETOOTH_ADVERTISE)
    fun hold(index: Int, encoding: Encoding = Encoding.SERVICE_UUID, intervalMs: Long = 200L) {
        stop()
        val tick = object : Runnable {
            @SuppressLint("MissingPermission")
            override fun run() {
                send(index, encoding, durationMs = 0L)
                handler.postDelayed(this, intervalMs)
            }
        }
        repeatRunnable = tick
        handler.post(tick)
    }

    /** Hold an arbitrary (command, checksum) pair by re-broadcasting on an interval. */
    @RequiresPermission(Manifest.permission.BLUETOOTH_ADVERTISE)
    fun holdRaw(command: String, checksum: String, intervalMs: Long = 200L) {
        stop()
        val tick = object : Runnable {
            @SuppressLint("MissingPermission")
            override fun run() {
                sendRaw(command, checksum, durationMs = 0L)
                handler.postDelayed(this, intervalMs)
            }
        }
        repeatRunnable = tick
        handler.post(tick)
    }

    /** Stop any repeating broadcast and take the advertisement down. */
    @RequiresPermission(Manifest.permission.BLUETOOTH_ADVERTISE)
    fun stop() {
        repeatRunnable?.let { handler.removeCallbacks(it) }
        repeatRunnable = null
        stopRunnable?.let { handler.removeCallbacks(it) }
        stopRunnable = null
        activeCallback?.let { advertiser?.stopAdvertising(it) }
        activeCallback = null
    }

    // MARK: - internals

    private fun buildServiceUuidData(command: String, checksum: String): AdvertiseData {
        val builder = AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .setIncludeTxPowerLevel(false)
        (head + listOf(command, checksum) + tail).forEach { builder.addServiceUuid(shortUuid(it)) }
        return builder.build()
    }

    private fun buildManufacturerData(payload: ByteArray): AdvertiseData =
        AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .setIncludeTxPowerLevel(false)
            .addManufacturerData(COMPANY_ID, payload)
            .build()

    @RequiresPermission(Manifest.permission.BLUETOOTH_ADVERTISE)
    private fun advertise(data: AdvertiseData, durationMs: Long): Boolean {
        val adv = advertiser ?: return false

        activeCallback?.let { adv.stopAdvertising(it) }
        stopRunnable?.let { handler.removeCallbacks(it) }

        val callback = object : AdvertiseCallback() {}
        activeCallback = callback
        adv.startAdvertising(settings, data, callback)

        if (durationMs > 0) {
            val runnable = Runnable {
                adv.stopAdvertising(callback)
                if (activeCallback === callback) activeCallback = null
            }
            stopRunnable = runnable
            handler.postDelayed(runnable, durationMs)
        }
        return true
    }
}
