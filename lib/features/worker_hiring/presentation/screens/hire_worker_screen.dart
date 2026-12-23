import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/price_text.dart';
import '../../data/models/public_worker_profile_model.dart';
import '../../data/models/work_booking_model.dart';
import '../../data/models/worker_profile_model.dart';
import '../../data/repositories/worker_hiring_repository.dart';
import '../../domain/work_booking_input.dart';
import '../../domain/worker_payment_method.dart';
import '../providers/worker_hiring_providers.dart';
import '../widgets/worker_profile_photo.dart';
import '../widgets/worker_verified_badge.dart';

/// Hire form for a public worker.
///
/// Only customer-entered fields are submitted. Ownership, worker snapshots,
/// daily salary, estimated total and initial `PENDING` status are assigned by
/// the `work_hire_bookings_*` database triggers.
class HireWorkerScreen extends ConsumerStatefulWidget {
  const HireWorkerScreen({super.key, required this.workerId});

  final String workerId;

  @override
  ConsumerState<HireWorkerScreen> createState() => _HireWorkerScreenState();
}

class _HireWorkerScreenState extends ConsumerState<HireWorkerScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _location = TextEditingController();
  final TextEditingController _days = TextEditingController(text: '1');
  final TextEditingController _contact = TextEditingController();
  final TextEditingController _instructions = TextEditingController();

  DateTime? _workDate;
  WorkerPaymentMethod _paymentMethod = WorkerPaymentMethod.cash;
  String? _dateError;
  String? _submitError;
  bool _submitting = false;

  @override
  void dispose() {
    _description.dispose();
    _location.dispose();
    _days.dispose();
    _contact.dispose();
    _instructions.dispose();
    super.dispose();
  }

  bool get _busy => _submitting;

  static DateTime _today() {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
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

  static String _fmtDate(DateTime date) =>
      DateFormat('d MMM yyyy').format(date);

  int? _validDays() {
    final int? days = int.tryParse(_days.text.trim());
    if (days == null || days < 1 || days > 30) return null;
    return days;
  }

  Future<void> _pickDate() async {
    if (_busy) return;
    final DateTime today = _today();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _workDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      helpText: 'Select work date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _workDate = DateTime(picked.year, picked.month, picked.day);
      _dateError = null;
      _submitError = null;
    });
  }

  void _onEdited(String _) {
    if (_submitError != null || _dateError != null) {
      setState(() {
        _submitError = null;
        _dateError = null;
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _submit(PublicWorkerProfileModel worker) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _submitError = null);

    final bool formValid = _formKey.currentState?.validate() ?? false;
    String? dateError;
    if (_workDate == null) {
      dateError = 'Select a work date.';
    } else if (_workDate!.isBefore(_today())) {
      dateError = 'Work date cannot be in the past.';
    }
    setState(() => _dateError = dateError);
    if (!formValid || dateError != null) return;

    setState(() => _submitting = true);
    final int days = _validDays()!;
    final String instructions = _instructions.text.trim();
    final WorkBookingInput input = WorkBookingInput(
      workerProfileId: worker.id,
      workDescription: _description.text.trim(),
      workLocation: _location.text.trim(),
      workDate: _workDate!,
      numberOfDays: days,
      contactNumber: _normalizeMobile(_contact.text),
      additionalInstructions: instructions.isEmpty ? null : instructions,
      paymentMethod: _paymentMethod,
    );

    final WorkBookingModel? booking = await ref
        .read(workerBookingControllerProvider.notifier)
        .createBooking(input);
    if (!mounted) return;
    setState(() => _submitting = false);

    if (booking == null) {
      final Object? error = ref.read(workerBookingControllerProvider).error;
      setState(() {
        _submitError = error == null
            ? 'Something went wrong. Please try again.'
            : mapError(error).userMessage;
      });
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Hire request sent to ${worker.fullName}.')),
      );
    context.pushReplacement(AppRoutes.workHireBookingDetailPath(booking.id));
  }

  @override
  Widget build(BuildContext context) {
    final WorkerHiringRepository? repo = ref.watch(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      return const Scaffold(
        appBar: _HireAppBar(),
        body: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Work Hire unavailable',
          message: 'Supabase is not configured for this build.',
        ),
      );
    }
    if (repo.currentUserId == null) {
      return Scaffold(
        appBar: const _HireAppBar(),
        body: EmptyState(
          icon: Icons.login_outlined,
          title: 'Sign in to continue',
          message: 'Sign in to hire a worker.',
          action: AppButton(
            label: 'Sign in',
            icon: Icons.login,
            expand: false,
            onPressed: () => context.go(AppRoutes.login),
          ),
        ),
      );
    }

    final AsyncValue<PublicWorkerProfileModel?> workerState = ref.watch(
      publicWorkerProfileProvider(widget.workerId),
    );
    final AsyncValue<WorkerProfileModel?> myProfile = ref.watch(
      myWorkerProfileProvider,
    );

    return Scaffold(
      appBar: const _HireAppBar(),
      body: workerState.when(
        loading: () => const LoadingView(message: 'Loading worker profile...'),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          key: const Key('hire_worker_profile_error'),
          title: 'Could not load worker',
          message: mapError(error, stackTrace: stackTrace).userMessage,
          onRetry: () =>
              ref.invalidate(publicWorkerProfileProvider(widget.workerId)),
        ),
        data: (PublicWorkerProfileModel? worker) {
          if (worker == null || !worker.isPubliclyAvailable) {
            return EmptyState(
              key: const Key('hire_worker_unavailable'),
              icon: Icons.person_off_outlined,
              title: 'Worker unavailable',
              message:
                  'This worker is not listed right now. They may be '
                  'unavailable or awaiting verification.',
              action: AppButton(
                label: 'Back to Find Workers',
                icon: Icons.arrow_back,
                variant: AppButtonVariant.outlined,
                expand: false,
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.workHireFindWorkers);
                  }
                },
              ),
            );
          }
          if (myProfile.value?.id == worker.id) {
            return EmptyState(
              key: const Key('hire_worker_self'),
              icon: Icons.person_outline,
              title: 'This is your worker profile',
              message: 'You cannot hire yourself.',
              action: AppButton(
                label: 'Back to profile',
                icon: Icons.arrow_back,
                variant: AppButtonVariant.outlined,
                expand: false,
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.workHireWorkerProfilePath(worker.id));
                  }
                },
              ),
            );
          }
          return _buildForm(context, repo, worker);
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    WorkerHiringRepository repo,
    PublicWorkerProfileModel worker,
  ) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? photoPath = worker.profilePhotoPath;
    final String? photoUrl = photoPath == null || photoPath.trim().isEmpty
        ? null
        : repo.getPublicPhotoUrl(photoPath);
    final int? days = _validDays();
    final int? estimatedTotal = days == null
        ? null
        : worker.expectedDailySalaryPaise * days;

    return Form(
      key: _formKey,
      child: ListView(
        key: const Key('hire_worker_form'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  WorkerProfilePhoto(photoUrl: photoUrl, size: 64),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                worker.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleMedium,
                              ),
                            ),
                            if (worker.isVerified) ...<Widget>[
                              const SizedBox(width: AppSpacing.sm),
                              const WorkerVerifiedBadge(),
                            ],
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${worker.primarySkill} · ${worker.workLocation}',
                          style: text.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: <Widget>[
                            PriceText(
                              worker.expectedDailySalaryPaise,
                              style: text.titleSmall?.copyWith(
                                color: colors.primary,
                              ),
                            ),
                            Text(
                              ' / day',
                              style: text.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            key: const Key('booking_work_description'),
            controller: _description,
            label: 'Work description',
            hint: 'Describe the work you need done',
            enabled: !_busy,
            maxLines: 3,
            textInputAction: TextInputAction.newline,
            onChanged: _onEdited,
            validator: (String? v) {
              final String value = v?.trim() ?? '';
              if (value.length < 5) {
                return 'Describe the work in at least 5 characters';
              }
              if (value.length > 1000) {
                return 'Use 1000 characters or fewer';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('booking_work_location'),
            controller: _location,
            label: 'Work location',
            hint: 'Address, area or landmark',
            enabled: !_busy,
            textInputAction: TextInputAction.next,
            onChanged: _onEdited,
            validator: (String? v) {
              final String value = v?.trim() ?? '';
              if (value.length < 2) return 'Enter the work location';
              if (value.length > 200) return 'Use 200 characters or fewer';
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          InkWell(
            key: const Key('booking_pick_date'),
            onTap: _busy ? null : _pickDate,
            child: InputDecorator(
              isEmpty: _workDate == null,
              decoration: InputDecoration(
                labelText: 'Work date',
                errorText: _dateError,
                prefixIcon: const Icon(Icons.calendar_today_outlined),
              ),
              child: Text(
                _workDate == null ? 'Select a date' : _fmtDate(_workDate!),
                style: _workDate == null
                    ? text.bodyMedium?.copyWith(color: colors.onSurfaceVariant)
                    : text.bodyMedium,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('booking_number_of_days'),
            controller: _days,
            label: 'Number of days',
            hint: '1 to 30',
            enabled: !_busy,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            onChanged: _onEdited,
            validator: (String? v) {
              final int? value = int.tryParse(v?.trim() ?? '');
              if (value == null || value < 1 || value > 30) {
                return 'Enter a number of days between 1 and 30';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('booking_contact_number'),
            controller: _contact,
            label: 'Contact number',
            hint: '10-digit mobile number',
            enabled: !_busy,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            onChanged: _onEdited,
            validator: Validators.phone,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('booking_additional_instructions'),
            controller: _instructions,
            label: 'Additional instructions (optional)',
            hint: 'Anything the worker should know',
            enabled: !_busy,
            maxLines: 2,
            textInputAction: TextInputAction.newline,
            onChanged: _onEdited,
            validator: (String? v) {
              if ((v?.trim().length ?? 0) > 1000) {
                return 'Use 1000 characters or fewer';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Payment method', style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children:
                <WorkerPaymentMethod>[
                      WorkerPaymentMethod.cash,
                      WorkerPaymentMethod.upi,
                    ]
                    .map((WorkerPaymentMethod method) {
                      final bool selected = _paymentMethod == method;
                      return ChoiceChip(
                        key: Key(
                          'booking_payment_${method.dbValue.toLowerCase()}',
                        ),
                        label: Text(method.label),
                        selected: selected,
                        onSelected: _busy
                            ? null
                            : (bool value) {
                                if (!value) return;
                                setState(() {
                                  _paymentMethod = method;
                                  _submitError = null;
                                });
                              },
                      );
                    })
                    .toList(growable: false),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _paymentMethod.description,
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.lg),
          Card(
            key: const Key('booking_estimate_card'),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text('Estimated total', style: text.titleMedium),
                      ),
                      if (estimatedTotal != null)
                        PriceText(
                          estimatedTotal,
                          key: const Key('booking_estimated_total'),
                          style: text.titleMedium?.copyWith(
                            color: colors.primary,
                          ),
                        )
                      else
                        Text(
                          '—',
                          key: const Key('booking_estimated_total'),
                          style: text.titleMedium,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    estimatedTotal == null
                        ? 'Enter a valid number of days to see an estimate.'
                        : 'Daily salary × $days ${days == 1 ? 'day' : 'days'}. '
                              'Final total is confirmed by the server on '
                              'submit.',
                    style: text.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_submitError != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _submitError!,
              key: const Key('booking_submit_error'),
              style: text.bodyMedium?.copyWith(color: colors.error),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('booking_submit'),
            label: 'Send hire request',
            icon: Icons.send_outlined,
            isLoading: _submitting,
            onPressed: _busy ? null : () => _submit(worker),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Your request will be sent to the worker for approval. The '
            'booking price is fixed at the time you submit.',
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _HireAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _HireAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) =>
      AppBar(title: const Text('Hire Worker'));
}
