import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// A one-line notice above content that is still shown: the device is
/// offline ([StatusBanner.offline]) or the last action failed. Optional
/// retry. For a screen with nothing to show, use `ErrorState` instead.
class StatusBanner extends StatelessWidget {
  const new({required String this.message, this.onRetry, super.key})
    : _kind = _Kind.error;

  /// No connection. [message] replaces the default "no internet" text, for
  /// example to say how old the data shown is.
  const new offline({this.onRetry, this.message, super.key})
    : _kind = _Kind.offline;

  /// Something the user should know about what is shown (for example
  /// "prices in dollars"), not a failure.
  const new notice({required String this.message, this.onRetry, super.key})
    : _kind = _Kind.notice;

  final String? message;
  final VoidCallback? onRetry;
  final _Kind _kind;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final (background, foreground, icon) = switch (_kind) {
      _Kind.offline => (
        colors.warningTint,
        colors.onWarningTint,
        Icons.wifi_off_rounded,
      ),
      _Kind.notice => (
        colors.warningTint,
        colors.onWarningTint,
        Icons.info_outline_rounded,
      ),
      _Kind.error => (
        colors.dangerTint,
        colors.onDangerTint,
        Icons.error_outline_rounded,
      ),
    };
    final retry = onRetry;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: KRadii.cardAll,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            KSpacing.s12,
            KSpacing.s4,
            KSpacing.s4,
            KSpacing.s4,
          ),
          child: Row(
            children: [
              Icon(icon, size: KSpacing.s20, color: foreground),
              const SizedBox(width: KSpacing.s8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: KSpacing.s8,
                  ),
                  child: Text(
                    message ?? l10n.offlineTitle,
                    style: context.typo.label.copyWith(color: foreground),
                  ),
                ),
              ),
              if (retry != null)
                TextButton(
                  onPressed: retry,
                  style: TextButton.styleFrom(
                    foregroundColor: foreground,
                    minimumSize: const Size(
                      KSpacing.minTouchTarget,
                      KSpacing.minTouchTarget,
                    ),
                  ),
                  child: Text(l10n.retry),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Kind { error, offline, notice }
