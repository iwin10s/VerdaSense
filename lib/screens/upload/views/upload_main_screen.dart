import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:verdasense/components/action_card.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/capture_screen.dart';
import 'package:verdasense/screens/upload/views/reference_object.dart';
import 'package:verdasense/screens/wound_detail/views/wound_detail_screen.dart';

// Step 1 of the upload flow: two actions (Capture or Upload) and a tips
// section. Pushed by openUploadFlow (upload_flow.dart), which provides the
// UploadBloc and the app bar.
class UploadMainScreen extends StatelessWidget {
  const UploadMainScreen({super.key});

  @override
  Widget build(BuildContext context) => const _UploadMainView();
}

class _UploadMainView extends StatelessWidget {
  const _UploadMainView();

  void _showAddCategoryDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add New Wound Type'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'e.g. Leg Wound, Burn'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = controller.text.trim();
              if (val.isNotEmpty) {
                context.read<UploadBloc>().add(UploadCategoryAdded(val));
              }
              Navigator.pop(dialogContext);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width * 0.85;

    // Success: refresh (realtime is off), close the flow, and open the
    // wound detail container for the saved site on its Latest tab.
    void navigateToAnalysis() {
      final site = context.read<UploadBloc>().state.woundType ?? kDefaultWoundSite;
      context.read<AnalysisBloc>().add(const AnalysisRefreshRequested());
      context.read<DashboardBloc>().add(const DashboardRefreshRequested());
      final navigator = Navigator.of(context);
      navigator.popUntil((route) => route.isFirst);
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => WoundDetailScreen(woundSite: site)),
      );
    }

    return BlocBuilder<UploadBloc, UploadState>(
      builder: (context, state) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Wound Category',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: state.categories.contains(state.woundType) ? state.woundType : null,
                      hint: const Text('Select category'),
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                      items: state.categories.map((cat) {
                        return DropdownMenuItem(value: cat, child: Text(cat));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          context.read<UploadBloc>().add(UploadWoundTypeSet(val));
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => _showAddCategoryDialog(context),
                    style: ElevatedButton.styleFrom(
                      shape: const CircleBorder(),
                      padding: const EdgeInsets.all(12),
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                    ),
                    child: const Icon(Icons.add, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Center(
                    child: SizedBox(
                      width: width,
                      child: ActionCard(
                        icon: Icons.camera_alt,
                        title: 'Capture New Image',
                        caption: "Use your device's camera to take a new photo of the wound.",
                        onTap: () async {
                          context.read<UploadBloc>().add(const UploadSourceSelected(UploadSource.camera));
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BlocProvider.value(
                                value: context.read<UploadBloc>(),
                                child: CaptureScreen(onAnalysisRequested: navigateToAnalysis),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: SizedBox(
                      width: width,
                      child: ActionCard(
                        icon: Icons.photo_library,
                        title: 'Upload From Gallery',
                        caption: "Select a wound image from your photo gallery for analysis.",
                        onTap: () async {
                          context.read<UploadBloc>().add(const UploadSourceSelected(UploadSource.gallery));
                          final picker = ImagePicker();
                          final picked = await picker.pickImage(source: ImageSource.gallery);
                          if (picked == null) return;
                          if (!context.mounted) return;
                          context.read<UploadBloc>().add(UploadImageCaptured(File(picked.path)));
                          if (!context.mounted) return;
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BlocProvider.value(
                                value: context.read<UploadBloc>(),
                                child: ReferenceObjectScreen(onAnalysisRequested: navigateToAnalysis),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text('Tips: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
              const SizedBox(height: 8),
              _TipsCard(
                tips: const [
                  'Ensure good lighting and avoid shadows.',
                  'Keep the camera parallel to the wound surface.',
                  'Avoid motion blur, hold steadily while capturing.',
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TipsCard extends StatelessWidget {
  final List<String> tips;
  const _TipsCard({required this.tips});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final tip in tips)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
                  Expanded(child: Text(tip)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
