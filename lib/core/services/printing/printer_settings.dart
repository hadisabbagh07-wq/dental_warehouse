import 'dart:convert';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';
import 'package:meta/meta.dart';

/// "الطابعة" on this device: every phone has its own.
@immutable
final class PrinterSettings {
  const new({this.usb, this.paper = PaperWidth.mm80, this.openDrawer = false});

  /// What was saved, or the defaults for anything missing or unreadable.
  factory fromJson(Map<String, Object?> json) => PrinterSettings(
    usb: switch (json['usb']) {
      {'vendor_id': final int vendorId, 'product_id': final int productId} &&
          final Map<String, Object?> usb =>
        UsbPrinterId(
          vendorId: vendorId,
          productId: productId,
          name: usb['name'] is String ? usb['name']! as String : null,
        ),
      _ => null,
    },
    paper:
        PaperWidth.values.where((p) => p.name == json['paper']).firstOrNull ??
        PaperWidth.mm80,
    openDrawer: json['open_drawer'] == true,
  );

  /// The chosen USB printer; null until one is chosen.
  final UsbPrinterId? usb;
  final PaperWidth paper;
  final bool openDrawer;

  /// Whether an admin chose a printer for this device.
  bool get printerSet => usb != null;

  PrinterSettings copyWith({
    UsbPrinterId? usb,
    PaperWidth? paper,
    bool? openDrawer,
  }) => PrinterSettings(
    usb: usb ?? this.usb,
    paper: paper ?? this.paper,
    openDrawer: openDrawer ?? this.openDrawer,
  );

  Map<String, Object?> toJson() => {
    if (usb case final usb?)
      'usb': {
        'vendor_id': usb.vendorId,
        'product_id': usb.productId,
        'name': usb.name,
      },
    'paper': paper.name,
    'open_drawer': openDrawer,
  };

  @override
  bool operator ==(Object other) =>
      other is PrinterSettings &&
      other.usb == usb &&
      other.paper == paper &&
      other.openDrawer == openDrawer;

  @override
  int get hashCode => Object.hash(usb, paper, openDrawer);
}

/// Keeps the [PrinterSettings] in the device's Hive box.
final class PrinterSettingsStore {
  const new(this._cache);

  final CachingServices _cache;

  PrinterSettings read() {
    try {
      final json = jsonDecode(_cache.getString(KKeys.printerSettings) ?? '');
      return json is Map<String, Object?>
          ? PrinterSettings.fromJson(json)
          : const PrinterSettings();
    } on FormatException {
      return const PrinterSettings();
    }
  }

  Future<void> save(PrinterSettings settings) =>
      _cache.putString(KKeys.printerSettings, jsonEncode(settings.toJson()));
}
