package com.dentalwarehouse.dental_warehouse

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Raw bytes to and from a USB printer (ADR-0009). It knows nothing about
 * receipts or ESC/POS: Dart opens the printer, writes, reads and closes it.
 *
 * Transfers run on one worker thread while the app is on screen. There is no
 * service and no background work, which MIUI may kill in the middle.
 *
 * Error codes: not_found, permission_denied, busy, timeout, disconnected.
 */
class UsbPrinterChannel(private val context: Context, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private class PrinterError(val code: String) : Exception(code)

    private class Session(
        val deviceName: String,
        val connection: UsbDeviceConnection,
        val face: UsbInterface,
        val output: UsbEndpoint,
        val input: UsbEndpoint?,
    )

    private val usb = context.getSystemService(Context.USB_SERVICE) as? UsbManager
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val methods = MethodChannel(messenger, "dental_warehouse/usb_printer")
    private val changes = EventChannel(messenger, "dental_warehouse/usb_printer/changes")

    /** The open printer. Touched on the worker thread only. */
    private var session: Session? = null

    // The rest is touched on the main thread only.
    private var events: EventChannel.EventSink? = null
    private var disposed = false
    private var waiting: Waiting? = null

    /** An `open` waiting for the user to answer Android's permission dialog. */
    private class Waiting(val device: UsbDevice, val result: MethodChannel.Result)

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                ACTION_PERMISSION -> onPermissionAnswered()
                UsbManager.ACTION_USB_DEVICE_ATTACHED -> events?.success(null)
                UsbManager.ACTION_USB_DEVICE_DETACHED -> {
                    onPrinterUnplugged()
                    events?.success(null)
                }
            }
        }
    }

    init {
        methods.setMethodCallHandler(this)
        changes.setStreamHandler(this)
        val filter = IntentFilter().apply {
            addAction(ACTION_PERMISSION)
            addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
            addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(receiver, filter)
        }
    }

    fun dispose() {
        disposed = true
        methods.setMethodCallHandler(null)
        changes.setStreamHandler(null)
        context.unregisterReceiver(receiver)
        waiting = null
        worker.execute { closeSession() }
        worker.shutdown()
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        events = sink
    }

    override fun onCancel(arguments: Any?) {
        events = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "devices" -> result.success(printers().map(::describe))
            "open" -> open(
                call.argument<Int>("vendorId") ?: 0,
                call.argument<Int>("productId") ?: 0,
                result,
            )
            "write" -> {
                val bytes = call.arguments as ByteArray
                inWorker(result) { write(bytes) }
            }
            "read" -> {
                val timeoutMs = call.arguments as Int
                inWorker(result) { read(timeoutMs) }
            }
            "portStatus" -> inWorker(result) { portStatus() }
            "close" -> inWorker(result) { closeSession() }
            else -> result.notImplemented()
        }
    }

    // ---- Finding the printer ----

    private fun printers(): List<UsbDevice> =
        usb?.deviceList?.values?.filter { printerInterface(it) != null }.orEmpty()

    /** The class 7 interface with a pipe to send on, if [device] has one. */
    private fun printerInterface(device: UsbDevice): UsbInterface? =
        (0 until device.interfaceCount)
            .map(device::getInterface)
            .firstOrNull {
                it.interfaceClass == UsbConstants.USB_CLASS_PRINTER &&
                    bulk(it, UsbConstants.USB_DIR_OUT) != null
            }

    private fun bulk(face: UsbInterface, direction: Int): UsbEndpoint? =
        (0 until face.endpointCount)
            .map(face::getEndpoint)
            .firstOrNull {
                it.type == UsbConstants.USB_ENDPOINT_XFER_BULK && it.direction == direction
            }

    private fun describe(device: UsbDevice) = mapOf(
        "vendorId" to device.vendorId,
        "productId" to device.productId,
        "name" to device.productName,
    )

    // ---- Opening it ----

    private fun open(vendorId: Int, productId: Int, result: MethodChannel.Result) {
        val device = printers().firstOrNull {
            it.vendorId == vendorId && it.productId == productId
        }
        when {
            usb == null || device == null -> result.error("not_found", null, null)
            usb.hasPermission(device) -> inWorker(result) { connect(device) }
            waiting != null -> result.error("busy", null, null)
            else -> {
                waiting = Waiting(device, result)
                usb.requestPermission(device, permissionIntent())
            }
        }
    }

    /**
     * Immutable, so Android cannot put its answer in the intent. That is
     * fine: [onPermissionAnswered] asks [UsbManager.hasPermission] instead.
     */
    private fun permissionIntent(): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(ACTION_PERMISSION).setPackage(context.packageName),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun onPermissionAnswered() {
        val (device, result) = waiting?.let { it.device to it.result } ?: return
        waiting = null
        if (usb?.hasPermission(device) == true) {
            inWorker(result) { connect(device) }
        } else {
            result.error("permission_denied", null, null)
        }
    }

    /** The cable came out while the permission dialog was open. */
    private fun onPrinterUnplugged() {
        val open = waiting ?: return
        if (printers().any { it.deviceName == open.device.deviceName }) return
        waiting = null
        open.result.error("not_found", null, null)
    }

    // ---- Talking to it (worker thread) ----

    private fun connect(device: UsbDevice) {
        if (session != null) throw PrinterError("busy")
        val face = printerInterface(device) ?: throw PrinterError("not_found")
        val output = bulk(face, UsbConstants.USB_DIR_OUT) ?: throw PrinterError("not_found")
        val connection = usb?.openDevice(device) ?: throw PrinterError("not_found")
        if (!connection.claimInterface(face, true)) {
            connection.close()
            throw PrinterError("busy")
        }
        session = Session(
            device.deviceName,
            connection,
            face,
            output,
            bulk(face, UsbConstants.USB_DIR_IN),
        )
    }

    private fun current(): Session = session ?: throw PrinterError("disconnected")

    /**
     * Sends all of [bytes]. A printer that is busy printing makes the
     * transfer wait; [WRITE_TIMEOUT_MS] without taking anything is a failure.
     */
    private fun write(bytes: ByteArray) {
        val open = current()
        var sent = 0
        while (sent < bytes.size) {
            val count = minOf(CHUNK_BYTES, bytes.size - sent)
            val moved = open.connection.bulkTransfer(
                open.output, bytes, sent, count, WRITE_TIMEOUT_MS,
            )
            if (moved <= 0) {
                throw PrinterError(if (isPluggedIn(open)) "timeout" else "disconnected")
            }
            sent += moved
        }
    }

    private fun isPluggedIn(open: Session) = usb?.deviceList?.containsKey(open.deviceName) == true

    /** What the printer sent back; empty when it says nothing in time. */
    private fun read(timeoutMs: Int): ByteArray {
        val open = current()
        val input = open.input ?: return ByteArray(0)
        val buffer = ByteArray(input.maxPacketSize)
        val count = open.connection.bulkTransfer(input, buffer, buffer.size, timeoutMs)
        return if (count > 0) buffer.copyOf(count) else ByteArray(0)
    }

    /**
     * GET_PORT_STATUS of the USB printer class. It travels beside the data,
     * so it is answered even while the printer refuses more data. -1 when
     * the printer does not support it.
     */
    private fun portStatus(): Int {
        val open = current()
        val buffer = ByteArray(1)
        val count = open.connection.controlTransfer(
            GET_PORT_STATUS_TYPE,
            GET_PORT_STATUS,
            0,
            (open.face.id shl 8) or open.face.alternateSetting,
            buffer,
            buffer.size,
            STATUS_TIMEOUT_MS,
        )
        return if (count == 1) buffer[0].toInt() and 0xFF else -1
    }

    private fun closeSession() {
        val open = session ?: return
        session = null
        open.connection.releaseInterface(open.face)
        open.connection.close()
    }

    /** Runs [work] on the worker thread and answers on the main thread. */
    private fun inWorker(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            val answer: () -> Unit = try {
                val value = work().takeUnless { it == Unit }
                ({ result.success(value) })
            } catch (error: PrinterError) {
                ({ result.error(error.code, null, null) })
            } catch (error: RuntimeException) {
                // For example a SecurityException when the permission went
                // away with the cable.
                ({ result.error("disconnected", error.javaClass.simpleName, null) })
            }
            main.post { if (!disposed) answer() }
        }
    }

    private companion object {
        const val ACTION_PERMISSION = "com.dentalwarehouse.dental_warehouse.USB_PERMISSION"
        const val CHUNK_BYTES = 4096
        const val WRITE_TIMEOUT_MS = 8000
        const val STATUS_TIMEOUT_MS = 500

        /** Device to host, class request, to an interface. */
        const val GET_PORT_STATUS_TYPE = 0xA1
        const val GET_PORT_STATUS = 1
    }
}
