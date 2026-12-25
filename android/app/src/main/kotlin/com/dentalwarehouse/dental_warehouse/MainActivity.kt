package com.dentalwarehouse.dental_warehouse

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var usbPrinter: UsbPrinterChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        usbPrinter = UsbPrinterChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        usbPrinter?.dispose()
        usbPrinter = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
