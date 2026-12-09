import 'package:dental_warehouse/core/design_system/components/error_state.dart';
import 'package:dental_warehouse/core/design_system/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/failure_exception.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/features/auth/presentation/failure_messages.dart';
import 'package:dental_warehouse/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown while the stored session is checked at start-up. The router
/// leaves this screen as soon as the session is known.
class SplashScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final retry = ref.read(sessionControllerProvider.notifier).retry;
    final l10n = context.l10n;

    final Widget body;
    if (session case AsyncError(:final error) when !session.isLoading) {
      final failure = error is FailureException
          ? error.failure
          : UnknownFailure(error);
      body =
          failure is NetworkFailure &&
              failure.kind == NetworkFailureKind.noConnection
          ? ErrorState.offline(onRetry: retry)
          : ErrorState(
              title: l10n.sessionErrorTitle,
              message: l10n.failureMessage(failure),
              onRetry: retry,
            );
    } else {
      body = const _Restoring();
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpacing.s24),
          child: Center(child: body),
        ),
      ),
    );
  }
}

class _Restoring extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Semantics(
      label: l10n.restoringSession,
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: AppSpacing.appMark,
            height: AppSpacing.appMark,
            decoration: BoxDecoration(
              color: colors.primaryTint,
              borderRadius: AppRadii.heroAll,
            ),
            child: Icon(
              Icons.medical_services_rounded,
              color: colors.primaryStrong,
              size: AppSpacing.s32,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(l10n.appTitle, style: context.typo.title),
          const SizedBox(height: AppSpacing.s24),
          const SizedBox(width: AppSpacing.s32 * 4, child: SkeletonLine()),
        ],
      ),
    );
  }
}
