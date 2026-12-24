import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/format/money.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../data/models/worker_profile_model.dart';
import '../../data/repositories/worker_hiring_repository.dart';
import '../../domain/worker_profile_input.dart';
import '../../domain/worker_skills.dart';
import '../../domain/worker_verification_status.dart';
import '../providers/worker_hiring_providers.dart';
import '../widgets/worker_status_badge.dart';

/// Worker registration, profile update and availability screen.
///
/// Never sends status, ownership or review fields: the database trigger keeps
/// new profiles `PENDING`, resets edited approved/rejected profiles to
/// `PENDING` and blocks edits to suspended profiles.
class WorkerRegistrationScreen extends ConsumerStatefulWidget {
  const WorkerRegistrationScreen({super.key});

  @override
  ConsumerState<WorkerRegistrationScreen> createState() =>
      _WorkerRegistrationScreenState();
}

class _WorkerRegistrationScreenState
    extends ConsumerState<WorkerRegistrationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullName = TextEditingController();
  final TextEditingController _mobile = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _dailySalary = TextEditingController();
  final TextEditingController _workLocation = TextEditingController();
  final TextEditingController _yearsExperience = TextEditingController();

  String? _primarySkill;
  final Set<String> _additionalSkills = <String>{};
  WorkerProfileModel? _profile;
  String? _existingPhotoPath;
  Uint8List? _pickedBytes;
  String? _pickedFileName;
  bool _isAvailable = true;
  bool _seeded = false;
  String? _localError;
  String? _busyAction;
  bool _availabilityBusy = false;

  @override
  void initState() {
    super.initState();
    _seedExisting();
  }

  @override
  void dispose() {
    _fullName.dispose();
    _mobile.dispose();
    _description.dispose();
    _dailySalary.dispose();
    _workLocation.dispose();
    _yearsExperience.dispose();
    super.dispose();
  }

  Future<void> _seedExisting() async {
    try {
      final WorkerProfileModel? profile = await ref.read(
        myWorkerProfileProvider.future,
      );
      if (!mounted) return;
      if (profile != null) {
        setState(() {
          _profile = profile;
          _fullName.text = profile.fullName;
          _mobile.text = profile.mobileNumber;
          _primarySkill = kWorkerPrimarySkills.contains(profile.primarySkill)
              ? profile.primarySkill
              : null;
          _additionalSkills
            ..clear()
            ..addAll(
              profile.additionalSkills.where(
                (String skill) =>
                    kWorkerPrimarySkills.contains(skill) &&
                    skill != _primarySkill,
              ),
            );
          _description.text = profile.description;
          _dailySalary.text = _paiseToInput(profile.expectedDailySalaryPaise);
          _workLocation.text = profile.workLocation;
          _yearsExperience.text = profile.yearsExperience?.toString() ?? '';
          _existingPhotoPath = profile.profilePhotoPath;
          _isAvailable = profile.isAvailable;
        });
      }
    } catch (_) {
      // Existing profile could not be loaded; the worker can still save one.
    } finally {
      if (mounted) setState(() => _seeded = true);
    }
  }

  bool get _busy =>
      _busyAction != null ||
      _availabilityBusy ||
      ref.read(workerProfileControllerProvider).isLoading;

  Future<void> _pickPhoto() async {
    if (_busy) return;
    try {
      final XFile? file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1024,
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedBytes = bytes;
        _pickedFileName = file.name;
        _localError = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _localError = mapError(error).userMessage);
      }
    }
  }

  Future<String?> _uploadPhotoIfNeeded() async {
    if (_pickedBytes == null || _pickedFileName == null) return null;
    final WorkerHiringRepository? repo = ref.read(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      throw const UnexpectedException(cause: 'Supabase is not configured.');
    }
    return repo.uploadProfilePhoto(
      bytes: _pickedBytes!,
      fileName: _pickedFileName!,
    );
  }

  WorkerProfileInput _collectInput({String? photoPath}) {
    return WorkerProfileInput(
      fullName: _fullName.text.trim(),
      mobileNumber: _normalizeMobile(_mobile.text),
      primarySkill: _primarySkill!,
      additionalSkills: _additionalSkills.toList()..sort(),
      description: _description.text.trim(),
      expectedDailySalaryPaise: Money.parseRupeesToPaise(_dailySalary.text)!,
      workLocation: _workLocation.text.trim(),
      profilePhotoPath: photoPath ?? _existingPhotoPath,
      yearsExperience: _yearsExperienceValue(),
      isAvailable: _isAvailable,
    );
  }

  int? _yearsExperienceValue() {
    final String value = _yearsExperience.text.trim();
    if (value.isEmpty) return null;
    return int.tryParse(value);
  }

  String _controllerError() {
    final Object? error = ref.read(workerProfileControllerProvider).error;
    if (error == null) return 'Something went wrong. Please try again.';
    return mapError(error).userMessage;
  }

  Future<void> _saveProfile() async {
    if (_busy) return;
    setState(() => _localError = null);
    if (!_formKey.currentState!.validate() || _primarySkill == null) {
      return;
    }
    setState(() => _busyAction = 'save');
    try {
      final String? photoPath = await _uploadPhotoIfNeeded();
      final WorkerVerificationStatus? previousStatus = _profile?.status;
      final bool ok = await ref
          .read(workerProfileControllerProvider.notifier)
          .saveProfile(_collectInput(photoPath: photoPath));
      if (!mounted) return;
      if (ok) {
        final WorkerProfileModel? saved = ref
            .read(workerProfileControllerProvider)
            .value;
        setState(() {
          if (saved != null) {
            _profile = saved;
            _existingPhotoPath = saved.profilePhotoPath;
            _isAvailable = saved.isAvailable;
          }
          _pickedBytes = null;
          _pickedFileName = null;
        });
        _showMessage(_savedMessage(saved?.status, previousStatus));
      } else {
        setState(() => _localError = _controllerError());
      }
    } catch (error) {
      if (mounted) {
        setState(() => _localError = mapError(error).userMessage);
      }
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _onAvailabilityChanged(bool value) async {
    if (_busy) return;
    if (_profile == null) {
      setState(() => _isAvailable = value);
      return;
    }
    final bool previous = _isAvailable;
    setState(() {
      _isAvailable = value;
      _availabilityBusy = true;
      _localError = null;
    });
    final bool ok = await ref
        .read(workerProfileControllerProvider.notifier)
        .setAvailability(isAvailable: value);
    if (!mounted) return;
    if (ok) {
      final WorkerProfileModel? saved = ref
          .read(workerProfileControllerProvider)
          .value;
      setState(() {
        if (saved != null) {
          _profile = saved;
          _isAvailable = saved.isAvailable;
        } else {
          _isAvailable = value;
        }
        _availabilityBusy = false;
      });
      _showMessage(
        value
            ? 'You are now available for work.'
            : 'You are now marked unavailable.',
      );
    } else {
      setState(() {
        _isAvailable = previous;
        _availabilityBusy = false;
      });
      _showMessage(_controllerError());
    }
  }

  static String _savedMessage(
    WorkerVerificationStatus? status,
    WorkerVerificationStatus? previousStatus,
  ) {
    if (status == WorkerVerificationStatus.pending &&
        (previousStatus == WorkerVerificationStatus.approved ||
            previousStatus == WorkerVerificationStatus.rejected)) {
      return 'Profile saved and sent for verification again.';
    }
    return switch (status) {
      WorkerVerificationStatus.pending =>
        'Profile saved. It is waiting for administrator verification.',
      WorkerVerificationStatus.approved => 'Profile saved.',
      WorkerVerificationStatus.rejected => 'Profile saved.',
      _ => 'Profile saved.',
    };
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  static String _paiseToInput(int paise) {
    if (paise % 100 == 0) return '${paise ~/ 100}';
    return (paise / 100).toStringAsFixed(2);
  }

  static String _normalizeMobile(String value) {
    String digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return digits;
  }

  @override
  Widget build(BuildContext context) {
    final WorkerHiringRepository? repo = ref.watch(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Register as Worker')),
        body: const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Work Hire unavailable',
          message: 'Supabase is not configured for this build.',
        ),
      );
    }
    if (repo.currentUserId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Register as Worker')),
        body: EmptyState(
          icon: Icons.login_outlined,
          title: 'Sign in to continue',
          message: 'Sign in to create or update your worker profile.',
          action: AppButton(
            label: 'Sign in',
            icon: Icons.login,
            expand: false,
            onPressed: () => context.go(AppRoutes.login),
          ),
        ),
      );
    }
    ref.watch(workerProfileControllerProvider);
    final WorkerProfileModel? profile = _profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Register as Worker')),
      body: !_seeded
          ? const LoadingView()
          : profile != null && !profile.canEdit
          ? _LockedProfile(profile: profile)
          : _buildForm(context, repo, profile),
    );
  }

  Widget _buildForm(
    BuildContext context,
    WorkerHiringRepository repo,
    WorkerProfileModel? profile,
  ) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Widget? previewPhoto = _pickedBytes != null
        ? Image.memory(_pickedBytes!, fit: BoxFit.cover)
        : _existingPhotoPath != null
        ? Image.network(
            repo.getPublicPhotoUrl(_existingPhotoPath!),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Center(
              child: Icon(Icons.broken_image_outlined, size: 36),
            ),
          )
        : null;

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (profile != null)
              _ProfileStatusCard(profile: profile)
            else
              Text(
                'Create your worker profile. An administrator reviews every '
                'profile before it appears in Find Workers.',
                style: text.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            _AvailabilityTile(
              isAvailable: _isAvailable,
              isExisting: profile != null,
              enabled: !_busy,
              onChanged: _onAvailabilityChanged,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              key: const Key('worker_full_name'),
              controller: _fullName,
              label: 'Full name',
              hint: 'Name customers will see',
              textInputAction: TextInputAction.next,
              validator: (String? v) {
                final String value = v?.trim() ?? '';
                if (value.length < 2) return 'Enter at least 2 characters';
                if (value.length > 100) return 'Use 100 characters or fewer';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('worker_mobile'),
              controller: _mobile,
              label: 'Mobile number',
              hint: '10-digit mobile number',
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              validator: Validators.phone,
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              key: const Key('worker_primary_skill'),
              initialValue: _primarySkill,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Primary skill'),
              items: kWorkerPrimarySkills
                  .map(
                    (String skill) => DropdownMenuItem<String>(
                      value: skill,
                      child: Text(skill),
                    ),
                  )
                  .toList(growable: false),
              onChanged: _busy
                  ? null
                  : (String? value) {
                      setState(() {
                        _primarySkill = value;
                        if (value != null) _additionalSkills.remove(value);
                        _localError = null;
                      });
                    },
              validator: (String? value) => value == null || value.isEmpty
                  ? 'Select your primary skill'
                  : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Additional skills (optional)', style: text.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Choose up to $kMaxAdditionalSkills more skills.',
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: kWorkerPrimarySkills
                  .where((String skill) => skill != _primarySkill)
                  .map((String skill) {
                    final bool selected = _additionalSkills.contains(skill);
                    return FilterChip(
                      key: Key('additional_skill_$skill'),
                      label: Text(skill),
                      selected: selected,
                      onSelected: _busy
                          ? null
                          : (bool value) {
                              setState(() {
                                if (value) {
                                  if (_additionalSkills.length >=
                                      kMaxAdditionalSkills) {
                                    _localError =
                                        'Select up to $kMaxAdditionalSkills '
                                        'additional skills.';
                                    return;
                                  }
                                  _additionalSkills.add(skill);
                                } else {
                                  _additionalSkills.remove(skill);
                                }
                                _localError = null;
                              });
                            },
                    );
                  })
                  .toList(growable: false),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              key: const Key('worker_description'),
              controller: _description,
              label: 'Description',
              hint: 'Describe your work experience and services',
              maxLines: 3,
              validator: (String? v) {
                final String value = v?.trim() ?? '';
                if (value.length < 5) return 'Enter at least 5 characters';
                if (value.length > 1000) {
                  return 'Use 1000 characters or fewer';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('worker_daily_salary'),
              controller: _dailySalary,
              label: 'Expected daily salary (₹)',
              hint: 'e.g. 800',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
              validator: (String? v) {
                final int? paise = Money.parseRupeesToPaise(v ?? '');
                if (paise == null) return 'Enter a valid daily salary';
                if (paise <= 0) return 'Enter an amount greater than zero';
                if (paise > 10000000) {
                  return 'Maximum daily salary is ₹1,00,000';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('worker_location'),
              controller: _workLocation,
              label: 'Work location',
              hint: 'Town, city or area you serve',
              textInputAction: TextInputAction.next,
              validator: (String? v) {
                final String value = v?.trim() ?? '';
                if (value.length < 2) return 'Enter your work location';
                if (value.length > 120) return 'Use 120 characters or fewer';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('worker_experience'),
              controller: _yearsExperience,
              label: 'Years of experience (optional)',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              validator: (String? v) {
                final String value = v?.trim() ?? '';
                if (value.isEmpty) return null;
                final int? years = int.tryParse(value);
                if (years == null) return 'Enter whole years (0-60)';
                if (years < 0 || years > 60) {
                  return 'Enter a number between 0 and 60';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Profile photo (optional)', style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _PhotoPicker(
              preview: previewPhoto,
              enabled: !_busy,
              onPick: _pickPhoto,
              onClear: () => setState(() {
                _pickedBytes = null;
                _pickedFileName = null;
                _existingPhotoPath = null;
              }),
            ),
            if (_localError != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _localError!,
                key: const Key('worker_form_error'),
                style: text.bodyMedium?.copyWith(color: colors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              key: const Key('worker_save_profile'),
              label: profile == null ? 'Create worker profile' : 'Save changes',
              icon: Icons.save_outlined,
              isLoading: _busyAction == 'save',
              onPressed: _busy ? null : _saveProfile,
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _ProfileStatusCard extends StatelessWidget {
  const _ProfileStatusCard({required this.profile});

  final WorkerProfileModel profile;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String reason = profile.statusReason?.trim() ?? '';
    final bool showReason =
        reason.isNotEmpty &&
        (profile.status == WorkerVerificationStatus.rejected ||
            profile.status == WorkerVerificationStatus.suspended);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text('Your worker profile', style: text.titleMedium),
                ),
                WorkerStatusBadge(status: profile.status),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(profile.status.description, style: text.bodyMedium),
            if (profile.status ==
                WorkerVerificationStatus.approved) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Saving changes to your details will send your profile for '
                'verification again.',
                style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
            if (showReason) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: colors.errorContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Reason from reviewer', style: text.labelLarge),
                    const SizedBox(height: AppSpacing.xs),
                    Text(reason, style: text.bodyMedium),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AvailabilityTile extends StatelessWidget {
  const _AvailabilityTile({
    required this.isAvailable,
    required this.isExisting,
    required this.enabled,
    required this.onChanged,
  });

  final bool isAvailable;
  final bool isExisting;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SwitchListTile(
        key: const Key('worker_availability_switch'),
        title: const Text('Available for work'),
        subtitle: Text(
          isAvailable
              ? (isExisting
                    ? 'Customers can find and book you when approved.'
                    : 'Your profile will be available once approved.')
              : 'You are hidden from Find Workers while unavailable.',
        ),
        value: isAvailable,
        onChanged: enabled ? onChanged : null,
      ),
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({
    required this.preview,
    required this.enabled,
    required this.onPick,
    required this.onClear,
  });

  final Widget? preview;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Column(
      children: <Widget>[
        InkWell(
          onTap: enabled ? onPick : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            key: const Key('worker_photo_picker'),
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child:
                preview ??
                const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.add_a_photo_outlined, size: 28),
                      SizedBox(height: AppSpacing.xs),
                      Text('Tap to choose a profile photo'),
                    ],
                  ),
                ),
          ),
        ),
        if (preview != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              TextButton.icon(
                onPressed: enabled ? onPick : null,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Change'),
              ),
              TextButton.icon(
                onPressed: enabled ? onClear : null,
                icon: const Icon(Icons.close),
                label: const Text('Remove'),
              ),
            ],
          ),
      ],
    );
  }
}

class _LockedProfile extends StatelessWidget {
  const _LockedProfile({required this.profile});

  final WorkerProfileModel profile;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: <Widget>[
        _ProfileStatusCard(profile: profile),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'This worker profile cannot be edited.',
                  style: text.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                _DetailRow(label: 'Name', value: profile.fullName),
                _DetailRow(label: 'Primary skill', value: profile.primarySkill),
                _DetailRow(
                  label: 'Daily salary',
                  value: Money.formatPaise(profile.expectedDailySalaryPaise),
                ),
                _DetailRow(label: 'Location', value: profile.workLocation),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(value, style: text.bodyMedium)),
        ],
      ),
    );
  }
}
