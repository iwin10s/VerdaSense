import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/blocs/reset_password_bloc.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/screens/profile/date_of_birth.dart';
import 'package:verdasense/screens/profile/profile_avatar.dart';
import 'package:verdasense/screens/profile/views/edit_profile_screen.dart';
import 'package:verdasense/screens/profile/widgets/change_password_dialog.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Picks a photo; returns its path or null (injectable for tests).
typedef PickPhoto = Future<String?> Function();

Future<String?> _pickFromGallery() async => (await ImagePicker().pickImage(source: ImageSource.gallery))?.path;

/// Profile tab (Stitch "Profile", decision AT). The shell owns the top bar
/// and the [ProfileBloc]. Header, Personal details, Security and Sign out;
/// no clinic group (one clinic), no preferences or privacy rows (features
/// that don't exist).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.pickPhoto = _pickFromGallery});

  final PickPhoto pickPhoto;

  static const String missingTitle = 'Add your details';
  static const String missingMessage = 'Add your name and phone number to book appointments.';
  static const String addDetailsLabel = 'Add details';
  static const String editLabel = 'Edit profile';
  static const String personalHeader = 'Personal details';
  static const String securityHeader = 'Security';
  static const String nameLabel = 'Name';
  static const String phoneLabel = 'Phone';
  static const String dobLabel = 'Date of birth';
  static const String notAdded = 'Not added';
  static const String changePasswordLabel = 'Change password';
  static const String signOutLabel = 'Sign out';
  static const String signOutTitle = 'Sign out?';
  static const String signOutMessage = "You'll need to sign in again to see your wounds and appointments.";
  static const String signOutCancel = 'Cancel';
  static const String signOutFailed = "Couldn't sign out. Try again.";
  static const String photoPickFailed = "Couldn't open your photos.";
  static const String photoFailed = "Couldn't update your photo. Try again.";

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _changePhoto(BuildContext context) async {
    final bloc = context.read<ProfileBloc>();
    String? path;
    try {
      path = await pickPhoto();
    } catch (_) {
      if (context.mounted) _snack(context, photoPickFailed);
      return;
    }
    if (path != null) bloc.add(ProfilePhotoUpdated(path));
  }

  void _edit(BuildContext context) => EditProfileScreen.open(context, context.read<ProfileBloc>());

  Future<void> _changePassword(BuildContext context) {
    final users = context.read<AuthenticationBloc>().userRepository;
    return showAppDialog<void>(
      context: context,
      builder: (_) => BlocProvider(
        create: (_) => ResetPasswordBloc(users),
        child: const ChangePasswordDialog(),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final bloc = context.read<ProfileBloc>();
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialog(
        tone: AppDialogTone.destructive,
        title: signOutTitle,
        message: signOutMessage,
        primaryAction: AppButton(
          label: signOutLabel,
          variant: AppButtonVariant.destructive,
          onPressed: () => Navigator.pop(dialogContext, true),
        ),
        secondaryAction: AppButton(
          label: signOutCancel,
          variant: AppButtonVariant.text,
          onPressed: () => Navigator.pop(dialogContext, false),
        ),
      ),
    );
    if (confirmed == true) bloc.add(const ProfileSignOutRequested());
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileBloc, ProfileState>(
      listenWhen: (prev, curr) =>
          (prev.photoStatus != curr.photoStatus && curr.photoStatus == ProfilePhotoStatus.failed) ||
          (prev.signOutStatus != curr.signOutStatus && curr.signOutStatus == ProfileSignOutStatus.failed),
      listener: (context, state) {
        if (state.photoStatus == ProfilePhotoStatus.failed) _snack(context, photoFailed);
        if (state.signOutStatus == ProfileSignOutStatus.failed) _snack(context, signOutFailed);
      },
      builder: (context, state) {
        final dob = parseDateOfBirth(state.dateOfBirth);
        ListRow detail(String label, IconData icon, String value) => ListRow(
              title: label,
              leading: Icon(icon),
              value: value.trim().isEmpty ? notAdded : value,
              onTap: () => _edit(context),
            );
        const divider = Divider(
          height: 1,
          thickness: 1,
          indent: AppSpacing.md,
          endIndent: AppSpacing.md,
          color: AppColors.divider,
        );

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          children: [
            if (state.missingBookingDetails) ...[
              InfoBanner(
                tone: InfoBannerTone.warning,
                title: missingTitle,
                message: missingMessage,
                trailing: AppButton(
                  label: addDetailsLabel,
                  variant: AppButtonVariant.tonal,
                  size: AppButtonSize.compact,
                  expand: false,
                  onPressed: () => _edit(context),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            AppCard(
              child: Column(
                children: [
                  AppAvatar(
                    name: state.name,
                    image: profileAvatarImage(state),
                    size: AvatarSize.lg,
                    onChangePhoto: () => _changePhoto(context),
                  ),
                  if (state.name.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.smd),
                    Text(
                      state.name,
                      textAlign: TextAlign.center,
                      style: AppTypography.headlineSm.copyWith(color: AppColors.textHeading),
                    ),
                  ],
                  if (state.email.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      state.email,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: editLabel,
                    leading: const Icon(Icons.edit_outlined),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => _edit(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: personalHeader, style: SectionHeaderStyle.overline),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: AppCardPadding.none,
              child: Column(
                children: [
                  detail(nameLabel, Icons.person_outline, state.name),
                  divider,
                  detail(phoneLabel, Icons.call_outlined, state.phone),
                  divider,
                  detail(dobLabel, Icons.calendar_today_outlined, dob == null ? '' : formatDate(dob)),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: securityHeader, style: SectionHeaderStyle.overline),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: AppCardPadding.none,
              child: ListRow(
                title: changePasswordLabel,
                leading: const Icon(Icons.lock_outline),
                onTap: () => _changePassword(context),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              padding: AppCardPadding.none,
              child: ListRow(
                title: signOutLabel,
                leading: const Icon(Icons.logout),
                destructive: true,
                showChevron: false,
                enabled: state.signOutStatus != ProfileSignOutStatus.signingOut,
                onTap: () => _confirmSignOut(context),
              ),
            ),
          ],
        );
      },
    );
  }
}
