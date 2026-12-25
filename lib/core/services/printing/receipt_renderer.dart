import 'dart:math';
import 'dart:ui' as ui;

import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/printing/mono_bitmap.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Turns a [PrintJob] into the black and white images a printer prints,
/// from top to bottom. Every printer shares it.
abstract interface class ReceiptRenderer {
  Future<List<MonoBitmap>> render(PrintJob job, PaperWidth paper);
}

/// Draws the receipt widget off screen, exactly [PaperWidth.dots] wide.
///
/// The text size and theme of the phone do not matter: a receipt always
/// prints at scale 1.0, in the light theme [receiptOf] brings. A long one
/// is cut into images of [_maxRows] rows, because a phone's graphics chip
/// refuses a picture of a few thousand rows.
final class WidgetReceiptRenderer implements ReceiptRenderer {
  const new({required this.receiptOf});

  /// The receipt of a job on its paper, without a frame.
  final Widget Function(PrintJob job) receiptOf;

  static const _maxRows = 1024;

  /// How wide the receipt is laid out before it is scaled to the dots.
  static double _layoutWidth(PaperWidth paper) => switch (paper) {
    PaperWidth.mm80 => KSpacing.receiptWidth,
    PaperWidth.mm58 => KSpacing.receiptWidthNarrow,
  };

  @override
  Future<List<MonoBitmap>> render(PrintJob job, PaperWidth paper) async {
    final width = paper.dots;
    final boundary = _ReceiptBoundary();
    final flutterView = ui.PlatformDispatcher.instance.views.first;
    final view = RenderView(
      view: flutterView,
      configuration: ViewConfiguration(
        logicalConstraints: BoxConstraints(
          minWidth: width.toDouble(),
          maxWidth: width.toDouble(),
        ),
        physicalConstraints: BoxConstraints(
          minWidth: width.toDouble(),
          maxWidth: width.toDouble(),
        ),
      ),
      child: boundary,
    );
    final pipeline = PipelineOwner()..rootNode = view;
    view.prepareInitialFrame();

    final focus = FocusManager();
    final owner = BuildOwner(focusManager: focus);
    RenderObjectToWidgetElement<RenderBox> attach(
      Widget? child, [
      RenderObjectToWidgetElement<RenderBox>? element,
    ]) => RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: child,
    ).attachToRenderTree(owner, element);

    final root = attach(_page(job, paper));
    try {
      owner
        ..buildScope(root)
        ..finalizeTree();
      pipeline
        ..flushLayout()
        ..flushCompositingBits()
        ..flushPaint();

      final height = boundary.size.height.ceil();
      return [
        for (var top = 0; top < height; top += _maxRows)
          await boundary.rows(top, min(_maxRows, height - top)),
      ];
    } finally {
      attach(null, root);
      owner
        ..buildScope(root)
        ..finalizeTree();
      pipeline.rootNode = null;
      view.dispose();
      focus.dispose();
    }
  }

  Widget _page(PrintJob job, PaperWidth paper) => MediaQuery(
    data: const MediaQueryData(),
    child: Localizations(
      locale: appLocale,
      delegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      child: FittedBox(
        fit: BoxFit.fitWidth,
        child: SizedBox(width: _layoutWidth(paper), child: receiptOf(job)),
      ),
    ),
  );
}

/// A repaint boundary that hands out a band of what it painted.
class _ReceiptBoundary extends RenderRepaintBoundary {
  Future<MonoBitmap> rows(int top, int count) async {
    final image = await (layer! as OffsetLayer).toImage(
      Rect.fromLTWH(0, top.toDouble(), size.width, count.toDouble()),
    );
    try {
      final data = await image.toByteData();
      return MonoBitmap.fromRgba(
        data!.buffer.asUint8List(),
        width: image.width,
        height: image.height,
      );
    } finally {
      image.dispose();
    }
  }
}
