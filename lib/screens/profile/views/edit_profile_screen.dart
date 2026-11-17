import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/screens/profile/date_of_birth.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Edit profile (not in Stitch; decision AT): name and phone (both required,
/// both needed to book) and an optional date of birth. Pushed from the
/// Profile tab and from Book's "Go to Profile".
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  static const String title = 'Edit profile';
  static const String nameLabel = 'Name';
  static const String phoneLabel = 'Phone';
  static const String phoneHint = '+60 12-345 6789';
  static const String dobLabel = 'Date of birth (optional)';
  static const String dobHint = 'Choose a date';
  static const String clearDobLabel = 'Clear date of birth';
  static const String saveLabel = 'Save';
  static const String nameRequired = 'Enter your name.';
  static const String phoneInvalid = 'Enter a phone number, e.g. +60 12-345 6789.';
  static const String bookingNote = 'Your name and phone number are needed to book appointments.';
  static const String savedMessage = 'Your details are saved.';
  static const String saveFailedMessage = "Couldn't save your details. Try again.";

  /// Opens the screen on [bloc] (the shell's ProfileBloc).
  static Future<void> open(BuildContext context, ProfileBloc bloc) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(value: bloc, child: const EditProfileScreen()),
      ),
    );
  }

  /// Null when [value] is a phone number: digits, spaces, `+` and `-`
  /// only, with 7 to 15 digits.
  static String? validatePhone(String value) {
    final text = value.trim();
    if (!RegExp(r'^[0-9+\- ]+$').hasMatch(text)) return phoneInvalid;
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '').length;
    return (digits < 7 || digits > 15) ? phoneInvalid : null;
  }

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final ProfileState _initial = context.read<ProfileBloc>().state;
  late final TextEditingController _name = TextEditingController(text: _initial.name);
  late final TextEditingController _phone = TextEditingController(text: _initial.phone);
  late final TextEditingController _dobText = TextEditingController();
  late DateTime? _dob = parseDateOfBirth(_initial.dateOfBirth);

  String? _nameError;
  String? _phoneError;

  /// True once Save was tapped here (the status may still be "saved" from
  /// an earlier visit).
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _syncDobText();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _dobText.dispose();
    super.dispose();
  }

  void _syncDobText() => _dobText.text = _dob == null ? '' : formatDate(_dob!);

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 40),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (picked != null && mounted) {
      setState(() {
        _dob = DateTime(picked.year, picked.month, picked.day);
        _syncDobText();
      });
    }
  }

  void _save() {
    final nameError = _name.text.trim().isEmpty ? EditProfileScreen.nameRequired : null;
    final phoneError = EditProfileScreen.validatePhone(_phone.text);
    setState(() {
      _nameError = nameError;
      _phoneError = phoneError;
    });
    if (nameError != null || phoneError != null) return;
    _submitted = true;
    context.read<ProfileBloc>().add(ProfileUpdated(
          name: _name.text,
          phone: _phone.text,
          dateOfBirth: storeDateOfBirth(_dob) ?? '',
        ));
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileBloc, ProfileState>(
      listenWhen: (prev, curr) => prev.saveStatus != curr.saveStatus,
      listener: (context, state) {
        if (!_submitted) return;
        if (state.saveStatus == ProfileSaveStatus.saved) {
          _snack(EditProfileScreen.savedMessage);
          Navigator.of(context).pop();
        } else if (state.saveStatus == ProfileSaveStatus.failed) {
          // What was typed stays in the fields.
          _snack(EditProfileScreen.saveFailedMessage);
        }
      },
      builder: (context, state) {
        final saving = state.saveStatus == ProfileSaveStatus.saving;
        return Scaffold(
          appBar: const AppTopBar.detail(title: EditProfileScreen.title),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    EditProfileScreen.bookingNote,
                    style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _name,
                    label: EditProfileScreen.nameLabel,
                    errorText: _nameError,
                    enabled: !saving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _phone,
                    label: EditProfileScreen.phoneLabel,
                    hint: EditProfileScreen.phoneHint,
                    errorText: _phoneError,
                    enabled: !saving,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.telephoneNumber],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _dobText,
                    label: EditProfileScreen.dobLabel,
                    hint: EditProfileScreen.dobHint,
                    readOnly: true,
                    enabled: !saving,
                    onTap: _pickDob,
                    suffix: _dob == null
                        ? const Icon(Icons.calendar_today_outlined)
                        : IconButton(
                            tooltip: EditProfileScreen.clearDobLabel,
                            icon: const Icon(Icons.close),
                            onPressed: saving
                                ? null
                                : () => setState(() {
                                      _dob = null;
                                      _syncDobText();
                                    }),
                          ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: EditProfileScreen.saveLabel,
                    isLoading: saving,
                    onPressed: saving ? null : _save,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
