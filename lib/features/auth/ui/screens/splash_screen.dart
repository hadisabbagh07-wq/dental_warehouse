import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/sahli_mark.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_state.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Shown while the stored session is checked at start-up. The router
/// leaves this screen as soon as the session is known.
class SplashScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state;
    final retry = context.read<SessionCubit>().restore;
    final l10n = context.l10n;

    final body = switch (session) {
      SessionFailureState(:final error)
          when error.type == ApiErrorType.network =>
        ErrorState.offline(onRetry: retry),
      SessionFailureState(:final error) => ErrorState(
        title: l10n.sessionErrorTitle,
        message: l10n.errorMessage(error),
        onRetry: retry,
      ),
      _ => const _Restoring(),
    };

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(KSpacing.s24),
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
    final l10n = context.l10n;
    return Semantics(
      label: l10n.restoringSession,
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SahliMark(height: KSpacing.appMark),
          const SizedBox(height: KSpacing.s16),
          Text(l10n.appTitle, style: context.typo.title),
          const SizedBox(height: KSpacing.s24),
          const SizedBox(width: KSpacing.s32 * 4, child: SkeletonLine()),
        ],
      ),
    );
  }
}
