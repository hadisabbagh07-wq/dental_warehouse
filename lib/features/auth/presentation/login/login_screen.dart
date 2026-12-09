import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/design_system/components/app_button.dart';
import 'package:dental_warehouse/core/design_system/components/app_text_field.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_radii.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/auth/domain/credentials.dart';
import 'package:dental_warehouse/features/auth/presentation/failure_messages.dart';
import 'package:dental_warehouse/features/auth/presentation/login/login_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Email and password sign-in. Navigation after success is the router's
/// job: it reacts to the session.
class LoginScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    TextInput.finishAutofillContext();
    await ref
        .read(loginControllerProvider.notifier)
        .submit(email: _email.text, password: _password.text);
  }

  void _fill(String email, String password) {
    _email.text = email;
    _password.text = password;
    ref.read(loginControllerProvider.notifier)
      ..edited(Credentials.emailField)
      ..edited(Credentials.passwordField);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final state = ref.watch(loginControllerProvider);
    final controller = ref.read(loginControllerProvider.notifier);
    final config = ref.watch(appConfigProvider);
    final showDemo = config.isDev && config.useFakeData;

    String? errorFor(String field) {
      final errors = state.fieldErrors[field];
      return errors == null || errors.isEmpty
          ? null
          : l10n.fieldError(errors.first);
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(AppSpacing.s24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.formMaxWidth,
              ),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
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
                    ),
                    const SizedBox(height: AppSpacing.s24),
                    Semantics(
                      header: true,
                      child: Text(l10n.loginTitle, style: typo.headline),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      l10n.loginSubtitle,
                      style: typo.body.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: AppSpacing.s32),
                    if (state.failure case final failure?) ...[
                      _InlineAlert(message: l10n.failureMessage(failure)),
                      const SizedBox(height: AppSpacing.s16),
                    ],
                    AppTextField(
                      key: const Key('login.email'),
                      label: l10n.emailLabel,
                      controller: _email,
                      hintText: 'name@example.com',
                      ltr: true,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.email,
                        AutofillHints.username,
                      ],
                      errorText: errorFor(Credentials.emailField),
                      enabled: !state.submitting,
                      onChanged: (_) =>
                          controller.edited(Credentials.emailField),
                      onSubmitted: (_) => _passwordFocus.requestFocus(),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    AppTextField(
                      key: const Key('login.password'),
                      label: l10n.passwordLabel,
                      controller: _password,
                      focusNode: _passwordFocus,
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      errorText: errorFor(Credentials.passwordField),
                      enabled: !state.submitting,
                      onChanged: (_) =>
                          controller.edited(Credentials.passwordField),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: AppSpacing.s24),
                    AppButton(
                      key: const Key('login.submit'),
                      label: l10n.signInButton,
                      onPressed: _submit,
                      isLoading: state.submitting,
                      expand: true,
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Text(
                      l10n.forgotPasswordHint,
                      textAlign: TextAlign.center,
                      style: typo.label.copyWith(color: colors.muted),
                    ),
                    if (showDemo) ...[
                      const SizedBox(height: AppSpacing.s32),
                      _DemoAccounts(
                        enabled: !state.submitting,
                        onWorker: () => _fill(
                          DemoAccounts.workerEmail,
                          DemoAccounts.workerPassword,
                        ),
                        onAdmin: () => _fill(
                          DemoAccounts.adminEmail,
                          DemoAccounts.adminPassword,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineAlert extends StatelessWidget {
  const new({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsetsDirectional.all(AppSpacing.s12),
        decoration: BoxDecoration(
          color: colors.dangerTint,
          borderRadius: AppRadii.thumbAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, color: colors.onDangerTint),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Text(
                message,
                style: context.typo.body.copyWith(color: colors.onDangerTint),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoAccounts extends StatelessWidget {
  const new({
    required this.enabled,
    required this.onWorker,
    required this.onAdmin,
  });

  final bool enabled;
  final VoidCallback onWorker;
  final VoidCallback onAdmin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: AppRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.demoAccountsTitle, style: typo.bodyStrong),
          const SizedBox(height: AppSpacing.s4),
          Text(
            '${DemoAccounts.workerEmail} · ${DemoAccounts.workerPassword}\n'
            '${DemoAccounts.adminEmail} · ${DemoAccounts.adminPassword}',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.end,
            style: typo.label.copyWith(color: colors.muted),
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              AppButton(
                label: l10n.useWorkerAccount,
                variant: AppButtonVariant.secondary,
                onPressed: enabled ? onWorker : null,
              ),
              AppButton(
                label: l10n.useAdminAccount,
                variant: AppButtonVariant.secondary,
                onPressed: enabled ? onAdmin : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
