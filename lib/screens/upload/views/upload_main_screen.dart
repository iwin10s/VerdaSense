import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/screens/upload/upload_routes.dart';
import 'package:image_picker/image_picker.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/gallery_photo.dart';
import 'package:verdasense/screens/upload/views/capture_screen.dart';
import 'package:verdasense/screens/upload/views/reference_object.dart';
import 'package:verdasense/screens/upload/widgets/capture_tips_list.dart';
import 'package:verdasense/screens/wound_detail/views/wound_detail_screen.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';

/// Picks a gallery photo; returns its path or null (injectable for tests).
typedef PickGalleryPhoto = Future<String?> Function();

Future<String?> _pickFromGallery() async => (await ImagePicker().pickImage(source: ImageSource.gallery))?.path;

/// Makes a picked photo usable; throws [UnsupportedPhotoFormat]. Calls
/// [onConverting] when a slow conversion starts (injectable for tests).
typedef PrepareGalleryPhoto = Future<String> Function(String path, {void Function()? onConverting});

/// On Android, non-JPEG/PNG photos are re-encoded or refused (decision AV).
Future<String> _prepare(String path, {void Function()? onConverting}) =>
    prepareGalleryPhoto(path, isAndroid: Platform.isAndroid, onConverting: onConverting);

/// Step 1 of 4: Choose (Stitch "New Wound Check — Step 1 of 3", decision AU).
/// Which wound (optional; none saves as "Unnamed wound"), then camera or
/// gallery, then tips. Pushed by openUploadFlow, which provides the
/// UploadBloc and the app bar.
class UploadMainScreen extends StatelessWidget {
  const UploadMainScreen({super.key, this.pickGalleryPhoto = _pickFromGallery, this.prepareGalleryPhoto = _prepare});

  final PickGalleryPhoto pickGalleryPhoto;
  final PrepareGalleryPhoto prepareGalleryPhoto;

  static const String stepLabel = 'Choose';
  static const String whichWoundTitle = 'Which wound?';
  static const String whichWoundSheetTitle = 'Choose a wound';
  static const String addWoundLabel = 'Add a new wound';
  static const String addWoundTitle = 'Add a wound';
  static const String addWoundField = 'Wound name';
  static const String addWoundHint = 'e.g. Left leg';
  static const String addWoundError = 'Enter a name.';
  static const String addLabel = 'Add';
  static const String cancelLabel = 'Cancel';
  static const String photoHeader = 'Add a photo';
  static const String cameraTitle = 'Take a photo';
  static const String cameraSubtitle = 'Use your camera';
  static const String galleryTitle = 'Choose from gallery';
  static const String gallerySubtitle = 'Use a photo you already have';
  static const String galleryFailed = "Couldn't open your photos.";
  static const String preparingPhoto = 'Preparing photo…';
  static const String unsupportedFormat = "This photo format isn't supported. Choose a JPEG photo.";
  static const String tipsTitle = 'Tips for a good measurement';
  static const List<CaptureTip> tips = [
    CaptureTip(icon: Icons.wb_sunny_outlined, title: 'Good, even light', description: 'Avoid shadows and flash glare.'),
    CaptureTip(
      icon: Icons.stay_current_portrait,
      title: 'Phone parallel to the skin',
      description: 'Hold the phone straight above the wound.',
    ),
    CaptureTip(
      icon: Icons.straighten,
      title: 'A ruler or an object of known length',
      description: "Place it next to the wound, inside the photo. You'll mark its length in the next step.",
    ),
    CaptureTip(icon: Icons.back_hand_outlined, title: 'Hold still', description: 'A sharp photo measures better.'),
  ];

  /// Success: refresh (realtime is off), close the flow, and open the wound
  /// detail container for the saved site on its Latest tab.
  static void _navigateToAnalysis(BuildContext context) {
    final site = context.read<UploadBloc>().state.woundType ?? kDefaultWoundSite;
    context.read<AnalysisBloc>().add(const AnalysisRefreshRequested());
    context.read<DashboardBloc>().add(const DashboardRefreshRequested());
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    navigator.push(MaterialPageRoute<void>(builder: (_) => WoundDetailScreen(woundSite: site)));
  }

  void _openCamera(BuildContext context) {
    final bloc = context.read<UploadBloc>()..add(const UploadSourceSelected(UploadSource.camera));
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: CaptureScreen(onAnalysisRequested: () => _navigateToAnalysis(context)),
      ),
    ));
  }

  Future<void> _openGallery(BuildContext context) async {
    final bloc = context.read<UploadBloc>()..add(const UploadSourceSelected(UploadSource.gallery));
    final messenger = ScaffoldMessenger.of(context);
    String? path;
    try {
      path = await pickGalleryPhoto();
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(galleryFailed)));
      return;
    }
    if (path == null || !context.mounted) return;

    // Android HEIC/WebP → JPEG can take a moment: a blocking progress dialog,
    // shown only while converting (decision AV).
    final dialogNavigator = Navigator.of(context, rootNavigator: true); // showDialog's
    var preparing = false;
    try {
      path = await prepareGalleryPhoto(path, onConverting: () {
        preparing = true;
        showAppDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const PopScope(
            canPop: false,
            child: AppDialog(
              title: preparingPhoto,
              content: Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Center(child: CircularProgressIndicator(semanticsLabel: preparingPhoto)),
              ),
            ),
          ),
        );
      });
    } catch (e) {
      if (preparing) dialogNavigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e is UnsupportedPhotoFormat ? unsupportedFormat : galleryFailed)));
      return;
    }
    if (preparing) dialogNavigator.pop();
    if (!context.mounted) return;
    bloc.add(UploadImageCaptured(File(path)));
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: kSetScaleRoute),
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: ReferenceObjectScreen(onAnalysisRequested: () => _navigateToAnalysis(context)),
      ),
    ));
  }

  Future<void> _chooseWound(BuildContext context) {
    final bloc = context.read<UploadBloc>();
    return showAppSheet<void>(
      context: context,
      builder: (sheetContext) => BlocProvider.value(
        value: bloc,
        child: BlocBuilder<UploadBloc, UploadState>(
          builder: (sheetContext, state) => AppSheet(
            title: whichWoundSheetTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final site in state.categories)
                  ListRow(
                    title: woundSiteLabel(site),
                    leading: const Icon(Icons.location_on_outlined),
                    showChevron: false,
                    trailing: site == state.woundType
                        ? const Icon(Icons.check, color: AppColors.primary, semanticLabel: 'Selected')
                        : null,
                    onTap: () {
                      bloc.add(UploadWoundTypeSet(site));
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                ListRow(
                  title: addWoundLabel,
                  leading: const Icon(Icons.add),
                  showChevron: false,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _addWound(context);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addWound(BuildContext context) async {
    final bloc = context.read<UploadBloc>();
    final name = await showAppDialog<String>(context: context, builder: (_) => const _AddWoundDialog());
    if (name != null) bloc.add(UploadCategoryAdded(name));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<UploadBloc, UploadState>(
      builder: (context, state) {
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          children: [
            const StepProgressHeader(step: 1, totalSteps: 4, stepLabel: stepLabel),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: whichWoundTitle),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: SelectChip(
                key: const ValueKey('upload-which-wound'),
                label: woundSiteLabel(state.woundType ?? kDefaultWoundSite),
                icon: Icons.location_on_outlined,
                onTap: () => _chooseWound(context),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: photoHeader, style: SectionHeaderStyle.overline),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: AppCardPadding.none,
              child: Column(
                children: [
                  ListRow(
                    title: cameraTitle,
                    subtitle: cameraSubtitle,
                    leading: const IconTile(icon: Icons.photo_camera_outlined, size: IconTileSize.sm),
                    onTap: () => _openCamera(context),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    indent: AppSpacing.md,
                    endIndent: AppSpacing.md,
                    color: AppColors.divider,
                  ),
                  ListRow(
                    title: galleryTitle,
                    subtitle: gallerySubtitle,
                    leading: const IconTile(icon: Icons.photo_library_outlined, size: IconTileSize.sm),
                    onTap: () => _openGallery(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const CaptureTipsList(title: tipsTitle, tips: tips),
          ],
        );
      },
    );
  }
}

/// "Add a wound": a name, required.
class _AddWoundDialog extends StatefulWidget {
  const _AddWoundDialog();

  @override
  State<_AddWoundDialog> createState() => _AddWoundDialogState();
}

class _AddWoundDialogState extends State<_AddWoundDialog> {
  final _name = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = UploadMainScreen.addWoundError);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: UploadMainScreen.addWoundTitle,
      content: AppTextField(
        controller: _name,
        label: UploadMainScreen.addWoundField,
        hint: UploadMainScreen.addWoundHint,
        errorText: _error,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _add(),
      ),
      primaryAction: AppButton(label: UploadMainScreen.addLabel, onPressed: _add),
      secondaryAction: AppButton(
        label: UploadMainScreen.cancelLabel,
        variant: AppButtonVariant.text,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}
