import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/logic/singleton/statics.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/auth/providers/login/login_cubit.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Email and password sign-in. Navigation after success is the router's
/// job: it reacts to the session.
class LoginScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocProvider(create: (_) => sl<LoginCubit>(), child: const _LoginForm());
}

class _LoginForm extends StatefulWidget {
  const new();

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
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
    await context.read<LoginCubit>().submit(
      email: _email.text,
      password: _password.text,
    );
  }

  void _fill(String email, String password) {
    _email.text = email;
    _password.text = password;
    context.read<LoginCubit>()
      ..edited(Credentials.emailField)
      ..edited(Credentials.passwordField);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final state = context.watch<LoginCubit>().state;
    final controller = context.read<LoginCubit>();
    final config = Statics.config;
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
            padding: const EdgeInsetsDirectional.all(KSpacing.s24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: KSpacing.formMaxWidth,
              ),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        width: KSpacing.appMark,
                        height: KSpacing.appMark,
                        decoration: BoxDecoration(
                          color: colors.primaryTint,
                          borderRadius: KRadii.heroAll,
                        ),
                        child: Icon(
                          Icons.medical_services_rounded,
                          color: colors.primaryStrong,
                          size: KSpacing.s32,
                        ),
                      ),
                    ),
                    const SizedBox(height: KSpacing.s24),
                    Semantics(
                      header: true,
                      child: Text(l10n.loginTitle, style: typo.headline),
                    ),
                    const SizedBox(height: KSpacing.s8),
                    Text(
                      l10n.loginSubtitle,
                      style: typo.body.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: KSpacing.s32),
                    if (state.error case final error?) ...[
                      _InlineAlert(message: l10n.errorMessage(error)),
                      const SizedBox(height: KSpacing.s16),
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
                      enabled: !state.isSubmitting,
                      onChanged: (_) =>
                          controller.edited(Credentials.emailField),
                      onSubmitted: (_) => _passwordFocus.requestFocus(),
                    ),
                    const SizedBox(height: KSpacing.s16),
                    AppTextField(
                      key: const Key('login.password'),
                      label: l10n.passwordLabel,
                      controller: _password,
                      focusNode: _passwordFocus,
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      errorText: errorFor(Credentials.passwordField),
                      enabled: !state.isSubmitting,
                      onChanged: (_) =>
                          controller.edited(Credentials.passwordField),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: KSpacing.s24),
                    AppButton(
                      key: const Key('login.submit'),
                      label: l10n.signInButton,
                      onPressed: _submit,
                      isLoading: state.isSubmitting,
                      expand: true,
                    ),
                    const SizedBox(height: KSpacing.s16),
                    Text(
                      l10n.forgotPasswordHint,
                      textAlign: TextAlign.center,
                      style: typo.label.copyWith(color: colors.muted),
                    ),
                    if (showDemo) ...[
                      const SizedBox(height: KSpacing.s32),
                      _DemoAccounts(
                        enabled: !state.isSubmitting,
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
        padding: const EdgeInsetsDirectional.all(KSpacing.s12),
        decoration: BoxDecoration(
          color: colors.dangerTint,
          borderRadius: KRadii.thumbAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, color: colors.onDangerTint),
            const SizedBox(width: KSpacing.s8),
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
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.demoAccountsTitle, style: typo.bodyStrong),
          const SizedBox(height: KSpacing.s4),
          Text(
            '${DemoAccounts.workerEmail} · ${DemoAccounts.workerPassword}\n'
            '${DemoAccounts.adminEmail} · ${DemoAccounts.adminPassword}',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.end,
            style: typo.label.copyWith(color: colors.muted),
          ),
          const SizedBox(height: KSpacing.s12),
          Wrap(
            spacing: KSpacing.s8,
            runSpacing: KSpacing.s8,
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
