import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// What the server noticed about something it saved, in its own words.
class ServerWarnings extends StatelessWidget {
  const new({required this.warnings, super.key});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, warning) in warnings.indexed) ...[
        if (i > 0) const SizedBox(height: KSpacing.s8),
        StatusBanner.notice(message: warning),
      ],
    ],
  );
}
