import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/localization/crm_localizations.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/theme/theme_mode_controller.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../../../user_management/domain/inputs/update_managed_user_input.dart';
import '../../../user_management/domain/repositories/user_management_repository.dart';
import 'account_otp_password_reset_section.dart';

/// Modal dialog for managing authenticated account profile, workspace
/// preferences (theme, brand palette, density, language), OTP-verified
/// password reset, and session termination.
///
/// NOTE: The User ID is permanent and strictly cannot be changed.
class AccountProfileDialog extends StatefulWidget {
  final CurrentUser user;
  final VoidCallback onLogout;
  final UserManagementRepository? userManagementRepository;
  final AuthRepository? authRepository;

  const AccountProfileDialog({
    super.key,
    required this.user,
    required this.onLogout,
    this.userManagementRepository,
    this.authRepository,
  });

  static Future<void> show(
    BuildContext context, {
    required CurrentUser user,
    required VoidCallback onLogout,
    UserManagementRepository? userManagementRepository,
    AuthRepository? authRepository,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => AccountProfileDialog(
        user: user,
        onLogout: onLogout,
        userManagementRepository: userManagementRepository,
        authRepository: authRepository,
      ),
    );
  }

  @override
  State<AccountProfileDialog> createState() => _AccountProfileDialogState();
}

class _AccountProfileDialogState extends State<AccountProfileDialog> {
  late final TextEditingController _userIdController;
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;

  bool _showPasswordResetFlow = false;
  String? _profileError;
  bool _isSavingProfile = false;

  static const _languageLabels = <String, String>{
    'en': 'English (EN)',
    'hi': 'हिन्दी (Hindi)',
    'mr': 'मराठी (Marathi)',
    'ta': 'தமிழ் (Tamil)',
    'te': 'తెలుగు (Telugu)',
    'bn': 'বাংলা (Bengali)',
    'gu': 'ગુજરાતી (Gujarati)',
    'kn': 'ಕನ್ನಡ (Kannada)',
  };

  @override
  void initState() {
    super.initState();
    _userIdController = TextEditingController(
      text: widget.user.effectiveUserId,
    );
    _nameController = TextEditingController(text: widget.user.displayName);
    _emailController = TextEditingController(
      text: widget.user.effectiveEmail.isNotEmpty
          ? widget.user.effectiveEmail
          : 'Not set',
    );
  }

  @override
  void dispose() {
    _userIdController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  T? _tryRead<T>(BuildContext context) {
    try {
      return context.read<T?>();
    } catch (_) {
      try {
        return context.read<T>();
      } catch (_) {
        return null;
      }
    }
  }

  AuthRepository? _resolveAuthRepository(BuildContext context) {
    return widget.authRepository ??
        _tryRead<AuthRepository>(context) ??
        _tryRead<AuthCubit>(context)?.repository;
  }

  Future<void> _handleSaveProfile() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      setState(() {
        _profileError = 'Display Name cannot be empty.';
      });
      return;
    }

    setState(() {
      _isSavingProfile = true;
      _profileError = null;
    });

    try {
      final repo =
          widget.userManagementRepository ??
          _tryRead<UserManagementRepository>(context);
      if (repo != null) {
        final managedUser =
            await repo.getUserById(widget.user.id) ??
            await repo.findUserByUserId(widget.user.id);
        if (managedUser != null) {
          await repo.updateUser(
            UpdateManagedUserInput(
              id: managedUser.id,
              displayName: newName,
              modules: managedUser.modules,
              permissions: managedUser.permissions,
            ),
          );
        }
      }

      if (mounted) {
        final updatedUser = widget.user.copyWith(displayName: newName);
        try {
          context.read<AuthCubit>().updateCurrentUser(updatedUser);
        } catch (_) {}

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account profile updated successfully.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _profileError = e.toString();
          _isSavingProfile = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      key: const Key('home_account_dialog'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with Avatar and User Info
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: colorScheme.primaryContainer,
                    child: Text(
                      widget.user.displayName.isNotEmpty
                          ? widget.user.displayName
                              .substring(0, 1)
                              .toUpperCase()
                          : 'U',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.user.displayName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: widget.user.isAdmin
                                ? colorScheme.primaryContainer
                                : colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            widget.user.isAdmin
                                ? 'Administrator'
                                : 'Standard User',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: widget.user.isAdmin
                                  ? colorScheme.onPrimaryContainer
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('account_dialog_close_button'),
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Section: Workspace Preferences (Appearance, Palette, Density, Language)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: ThemeModeController.instance,
                      builder: (context, mode, _) {
                        final platformDark =
                            MediaQuery.platformBrightnessOf(context) ==
                            Brightness.dark;
                        final systemLabel = platformDark
                            ? 'System (Dark)'
                            : 'System (Light)';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Appearance',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  key: const Key('theme_mode_system'),
                                  avatar: const Icon(
                                    Icons.brightness_auto_outlined,
                                    size: 16,
                                  ),
                                  label: Text(systemLabel),
                                  selected: mode == ThemeMode.system,
                                  onSelected: (_) => ThemeModeController
                                      .instance
                                      .useSystemTheme(),
                                ),
                                ChoiceChip(
                                  key: const Key('theme_mode_light'),
                                  avatar: const Icon(
                                    Icons.light_mode_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Light'),
                                  selected: mode == ThemeMode.light,
                                  onSelected: (_) => ThemeModeController
                                      .instance
                                      .setThemeMode(ThemeMode.light),
                                ),
                                ChoiceChip(
                                  key: const Key('theme_mode_dark'),
                                  avatar: const Icon(
                                    Icons.dark_mode_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Dark'),
                                  selected: mode == ThemeMode.dark,
                                  onSelected: (_) => ThemeModeController
                                      .instance
                                      .setThemeMode(ThemeMode.dark),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    // Brand Palette Swatches
                    ValueListenableBuilder<ThemeSettings>(
                      valueListenable: ThemeSettingsController.instance,
                      builder: (context, settings, _) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              CrmLocalizations.of(context).secondaryColor,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final brand in CrmBrandTheme.values)
                                  ChoiceChip(
                                    key: Key('brand_theme_${brand.name}'),
                                    avatar: CircleAvatar(
                                      radius: 7,
                                      backgroundColor: brand.lightSeed,
                                    ),
                                    label: Text(
                                      brand.displayName.split(' ').last,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    selected: settings.brandTheme == brand,
                                    onSelected: (_) => ThemeSettingsController
                                        .instance
                                        .setBrandTheme(brand),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Interface Density',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final density in CrmUiDensity.values)
                                  ChoiceChip(
                                    key: Key('ui_density_${density.name}'),
                                    label: Text(
                                      density.displayName,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    selected: settings.density == density,
                                    onSelected: (_) => ThemeSettingsController
                                        .instance
                                        .setDensity(density),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    // Language Selector
                    ValueListenableBuilder<Locale>(
                      valueListenable: LocaleController.instance,
                      builder: (context, locale, _) {
                        return Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.translate_outlined,
                                  size: 18,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  CrmLocalizations.of(context).language,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 160),
                              child: DropdownButton<String>(
                                key: const Key('account_dialog_language_dropdown'),
                                isExpanded: true,
                                value: _languageLabels
                                        .containsKey(locale.languageCode)
                                    ? locale.languageCode
                                    : 'en',
                                isDense: true,
                                underline: const SizedBox.shrink(),
                                items: _languageLabels.entries
                                    .map(
                                      (entry) => DropdownMenuItem<String>(
                                        value: entry.key,
                                        child: Text(
                                          entry.value,
                                          style: theme.textTheme.bodySmall,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (code) {
                                  if (code != null) {
                                    LocaleController.instance
                                        .setLanguageCode(code);
                                  }
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section: Profile Attributes
              Text(
                'Profile Details',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),

              TextField(
                key: const Key('account_user_id_field'),
                controller: _userIdController,
                readOnly: true,
                enabled: false,
                decoration: InputDecoration(
                  labelText: 'User ID',
                  helperText: 'User ID cannot be changed',
                  helperStyle: TextStyle(color: colorScheme.outline),
                  prefixIcon: const Icon(Icons.lock_outline, size: 20),
                  filled: true,
                  fillColor:
                      colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                key: const Key('account_display_name_field'),
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full / Display Name',
                  prefixIcon: Icon(Icons.person_outline, size: 20),
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                key: const Key('account_email_field'),
                controller: _emailController,
                readOnly: true,
                enabled: false,
                decoration: InputDecoration(
                  labelText: 'Corporate Email',
                  helperText: 'Managed by workspace directory',
                  helperStyle: TextStyle(color: colorScheme.outline),
                  prefixIcon: const Icon(Icons.email_outlined, size: 20),
                  filled: true,
                  fillColor:
                      colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                ),
              ),

              if (_profileError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _profileError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 12),

              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  key: const Key('account_save_profile_button'),
                  onPressed: _isSavingProfile ? null : _handleSaveProfile,
                  child: _isSavingProfile
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save Profile Changes'),
                ),
              ),

              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 12),

              // Section: OTP-Verified Password Reset
              LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 360;
                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Security & Password',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'OTP verification required to reset password',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const Key('account_reset_password_button'),
                            icon: Icon(
                              _showPasswordResetFlow
                                  ? Icons.keyboard_arrow_up
                                  : Icons.lock_reset,
                              size: 18,
                            ),
                            label: Text(
                              _showPasswordResetFlow ? 'Hide' : 'Reset Password',
                            ),
                            onPressed: () {
                              setState(() {
                                _showPasswordResetFlow =
                                    !_showPasswordResetFlow;
                              });
                            },
                          ),
                        ),
                      ],
                    );
                  }
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Security & Password',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'OTP verification required to reset password',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('account_reset_password_button'),
                        icon: Icon(
                          _showPasswordResetFlow
                              ? Icons.keyboard_arrow_up
                              : Icons.lock_reset,
                          size: 18,
                        ),
                        label: Text(
                          _showPasswordResetFlow ? 'Hide' : 'Reset Password',
                        ),
                        onPressed: () {
                          setState(() {
                            _showPasswordResetFlow = !_showPasswordResetFlow;
                          });
                        },
                      ),
                    ],
                  );
                },
              ),

              if (_showPasswordResetFlow) ...[
                const SizedBox(height: 10),
                AccountOtpPasswordResetSection(
                  userId: widget.user.effectiveEmail.isNotEmpty
                      ? widget.user.effectiveEmail
                      : widget.user.effectiveUserId,
                  authRepository: _resolveAuthRepository(context),
                  onPasswordChanged: () {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Password changed successfully.'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    setState(() {
                      _showPasswordResetFlow = false;
                    });
                  },
                ),
              ],

              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 16),

              FilledButton.icon(
                key: const Key('account_logout_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.errorContainer,
                  foregroundColor: colorScheme.onErrorContainer,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.logout),
                label: const Text(
                  'Logout',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  Navigator.of(context).pop();
                  widget.onLogout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
