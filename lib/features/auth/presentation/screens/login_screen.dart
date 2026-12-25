import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/backend_warmup_service.dart';
import '../../domain/repositories/auth_repository.dart';
import '../bloc/auth_cubit.dart';
import '../bloc/auth_state.dart';
import '../widgets/email_otp_reset_dialog.dart';

/// Authentication screen presenting the User ID, Password, and Login controls.
class LoginScreen extends StatefulWidget {
  final AuthRepository? authRepository;
  final AppConfig appConfig;

  const LoginScreen({
    super.key,
    this.authRepository,
    this.appConfig = AppConfig.development,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _userIdController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;

  @override
  void dispose() {
    _userIdController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _openForgotPassword() async {
    AuthRepository? repository = widget.authRepository;
    if (repository == null) {
      try {
        repository = context.read<AuthCubit>().repository;
      } catch (_) {
        try {
          repository = context.read<AuthRepository>();
        } catch (_) {}
      }
    }

    if (repository == null) return;

    final resetUserId = await EmailOtpResetDialog.show(
      context,
      repository: repository,
      initialIdentifier: _userIdController.text.trim(),
    );

    if (resetUserId != null && mounted) {
      setState(() {
        _userIdController.text = resetUserId;
        _passwordController.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const Key('login_password_reset_success_snackbar'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF16A34A),
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          content: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Password updated successfully! Please sign in with your new password.',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  void _fillDemoCredentials(String userId, String password) {
    context.read<AuthCubit>().clearFailure();
    setState(() {
      _userIdController.text = userId;
      _passwordController.text = password;
    });
  }

  void _submit() {
    context.read<AuthCubit>().clearFailure();

    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthCubit>().login(
            userId: _userIdController.text,
            password: _passwordController.text,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF0A0A0B)
          : const Color(0xFFF5F6F5),
      body: SafeArea(
          child: BlocConsumer<AuthCubit, AuthState>(
            listener: (context, state) {},
            builder: (context, state) {
              final isAuthenticating = state is AuthAuthenticating;
              final errorMessage = state is AuthFailure ? state.message : null;

              return LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 900;

                  final formCard = ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Card(
                      elevation: isDark ? 0 : 1,
                      shadowColor: Colors.black.withValues(alpha: 0.06),
                      color: isDark ? const Color(0xFF131316) : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: isDark
                              ? const Color(0xFF27272C)
                              : const Color(0xFFE2E6E3),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: constraints.maxWidth < 400 ? 22.0 : 34.0,
                          vertical: 34.0,
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (!isWide) ...[
                                _buildBrandMark(colorScheme),
                                const SizedBox(height: 18),
                                Text(
                                  'Vinay Enterprise CRM',
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.2,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                              ] else ...[
                                Row(
                                  children: [
                                    _buildBrandMark(colorScheme, size: 46),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Workspace Sign-In',
                                            style: theme.textTheme.titleLarge
                                                ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            'Vinay Enterprise CRM',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: colorScheme.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                              ],
                              Text(
                                'Sign in to access your business workspace',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                textAlign:
                                    isWide ? TextAlign.left : TextAlign.center,
                              ),
                              const SizedBox(height: 26),

                              if (errorMessage != null) ...[
                                Container(
                                  key: const Key('login_error_banner'),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: colorScheme.errorContainer,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_outline,
                                        size: 20,
                                        color: colorScheme.onErrorContainer,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          errorMessage,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: colorScheme.onErrorContainer,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 18),
                              ],

                              TextFormField(
                                key: const Key('login_user_id_field'),
                                controller: _userIdController,
                                enabled: !isAuthenticating,
                                decoration: const InputDecoration(
                                  labelText: 'User ID',
                                  hintText: 'Enter your User ID',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                textInputAction: TextInputAction.next,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'User ID is required.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),

                              TextFormField(
                                key: const Key('login_password_field'),
                                controller: _passwordController,
                                enabled: !isAuthenticating,
                                obscureText: _obscurePassword,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  hintText: 'Enter your password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    key: const Key(
                                      'login_password_visibility_toggle',
                                    ),
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    tooltip: _obscurePassword
                                        ? 'Show password'
                                        : 'Hide password',
                                    onPressed: isAuthenticating
                                        ? null
                                        : () {
                                            setState(() {
                                              _obscurePassword =
                                                  !_obscurePassword;
                                            });
                                          },
                                  ),
                                ),
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Password is required.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 8),

                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (widget.appConfig.dataSourceMode ==
                                      DataSourceMode.mock)
                                    PopupMenuButton<String>(
                                      key: const Key('login_demo_access_menu'),
                                      enabled: !isAuthenticating,
                                      tooltip: 'Autofill Demo Account',
                                      onSelected: (choice) {
                                        if (choice == 'admin') {
                                          _fillDemoCredentials(
                                            'admin',
                                            'admin123',
                                          );
                                        } else {
                                          _fillDemoCredentials(
                                            'user',
                                            'user123',
                                          );
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                          value: 'admin',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.admin_panel_settings_outlined,
                                                size: 18,
                                              ),
                                              SizedBox(width: 8),
                                              Text('System Administrator'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'user',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.person_outline,
                                                size: 18,
                                              ),
                                              SizedBox(width: 8),
                                              Text('Sales Representative'),
                                            ],
                                          ),
                                        ),
                                      ],
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.auto_awesome_outlined,
                                              size: 15,
                                              color: colorScheme.primary,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Demo Access',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: colorScheme.primary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  else
                                    const SizedBox.shrink(),
                                  TextButton(
                                    key: const Key(
                                      'login_forgot_password_button',
                                    ),
                                    onPressed: isAuthenticating
                                        ? null
                                        : _openForgotPassword,
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 2,
                                      ),
                                    ),
                                    child: Text(
                                      'Forgot Password?',
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color: colorScheme.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),

                              SizedBox(
                                height: 48,
                                child: FilledButton(
                                  key: const Key('login_submit_button'),
                                  onPressed: isAuthenticating ? null : _submit,
                                  child: isAuthenticating
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text(
                                          'LOGIN',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              _buildFooterStatus(theme, colorScheme),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );

                  if (!isWide) {
                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24.0),
                        child: formCard,
                      ),
                    );
                  }

                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32.0),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1020),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 11,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 40),
                                child: _buildEnterpriseShowcase(
                                  theme,
                                  colorScheme,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: Center(child: formCard),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
  }

  Widget _buildFooterStatus(ThemeData theme, ColorScheme colorScheme) {
    if (widget.appConfig.dataSourceMode != DataSourceMode.api) {
      return SizedBox(
        height: 18,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.verified_user_outlined,
              size: 14,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Local Enterprise Sandbox Mode',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 18,
      child: ValueListenableBuilder<BackendWarmupState>(
        valueListenable: BackendWarmupService.instance.status,
        builder: (context, warmup, _) {
          final (Widget icon, String label, Color textColor) = switch (warmup) {
            BackendWarmupState.warming => (
                SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: colorScheme.primary,
                  ),
                ),
                'Waking up server...',
                colorScheme.onSurfaceVariant,
              ),
            BackendWarmupState.ready => (
                Icon(
                  Icons.check_circle_outline,
                  size: 14,
                  color: colorScheme.primary,
                ),
                'Server ready',
                colorScheme.primary,
              ),
            BackendWarmupState.unreachable => (
                Icon(
                  Icons.cloud_off_outlined,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                'Server unreachable — retry on login',
                colorScheme.onSurfaceVariant,
              ),
            BackendWarmupState.idle => (
                Icon(
                  Icons.verified_user_outlined,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                'Connected to Enterprise API',
                colorScheme.onSurfaceVariant,
              ),
          };

          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(color: textColor),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBrandMark(ColorScheme colorScheme, {double size = 72}) {
    return Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.asset(
          'assets/images/app_logo.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.business_center,
              size: size * 0.5,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEnterpriseShowcase(ThemeData theme, ColorScheme colorScheme) {
    const highlights = [
      (
        Icons.hub_outlined,
        'Unified Operations Suite',
        'Leads, calling, inventory, procurement, dispatch, HR, and payroll in one workspace.',
      ),
      (
        Icons.shield_outlined,
        'Role-Based Governance',
        'Strict module access policies, multi-tier approval workflows, and hardware-backed tokens.',
      ),
      (
        Icons.insights_outlined,
        'Real-Time Telemetry & Audit',
        'Live operational KPIs, structured audit logs, and multi-format CSV, XLSX, and PDF exports.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'ENTERPRISE OPERATIONS SUITE',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.9,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Operate your entire revenue & supply chain with precision.',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Centralized customer pipelines, procurement controls, and workforce governance built for speed and accountability.',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        for (final item in highlights) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Icon(item.$1, size: 20, color: colorScheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.$2,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$3,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
        ],
      ],
    );
  }
}
