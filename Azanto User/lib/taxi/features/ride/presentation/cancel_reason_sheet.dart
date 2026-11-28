import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tx_colors.dart';
import '../application/ride_providers.dart';
import '../data/models/cancellation_reason_model.dart';

/// What the rider chose in the cancel sheet.
class CancelReasonResult {
  final String? reasonId;
  final String title;
  final String note;

  const CancelReasonResult({this.reasonId, required this.title, this.note = ''});
}

/// Used whenever the backend list is empty or cannot be loaded, so the rider
/// always has reasons to pick from. Their ids start with `default_` and are not
/// sent to the backend as a reasonId (the title/note are).
const _defaultReasons = <CancellationReasonModel>[
  CancellationReasonModel(id: 'default_slow', title: 'Driver is taking too long to arrive'),
  CancellationReasonModel(id: 'default_asked', title: 'Driver asked me to cancel'),
  CancellationReasonModel(id: 'default_not_moving', title: 'Driver is not moving towards pickup'),
  CancellationReasonModel(id: 'default_mistake', title: 'Booked by mistake'),
  CancellationReasonModel(id: 'default_plan', title: 'Plan changed / No longer need a ride'),
  CancellationReasonModel(id: 'default_wrong_loc', title: 'Wrong pickup or drop location'),
  CancellationReasonModel(id: 'default_other_ride', title: 'Found another ride'),
  CancellationReasonModel(id: 'default_fare', title: 'Fare is too high'),
  CancellationReasonModel(id: 'default_other', title: 'Other', requiresNote: true),
];

final _cancellationReasonsProvider =
    FutureProvider.autoDispose<List<CancellationReasonModel>>((ref) async {
  try {
    final list = await ref.read(rideRepositoryProvider).getCancellationReasons();
    return list.isEmpty ? _defaultReasons : list;
  } catch (_) {
    return _defaultReasons;
  }
});

/// Asks the rider why they are cancelling before the ride is cancelled.
///
/// Reasons come from the backend (admin-managed) with a built-in fallback list.
///
/// Returns null if the rider backs out — the caller must treat that as "do not
/// cancel", not as "cancelled with no reason".
Future<CancelReasonResult?> showCancelReasonSheet(BuildContext context) {
  return showModalBottomSheet<CancelReasonResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _CancelReasonSheet(),
  );
}

class _CancelReasonSheet extends ConsumerStatefulWidget {
  const _CancelReasonSheet();

  @override
  ConsumerState<_CancelReasonSheet> createState() => _CancelReasonSheetState();
}

class _CancelReasonSheetState extends ConsumerState<_CancelReasonSheet> {
  CancellationReasonModel? _selected;
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    final selected = _selected;
    if (selected == null) return false;
    if (selected.requiresNote && _noteController.text.trim().isEmpty) return false;
    return true;
  }

  void _submit() {
    final selected = _selected;
    if (selected == null || !_canSubmit) return;
    final isDefault = selected.id.startsWith('default_');

    Navigator.of(context).pop(
      CancelReasonResult(
        reasonId: isDefault ? null : selected.id,
        title: selected.title,
        note: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reasonsAsync = ref.watch(_cancellationReasonsProvider);
    final reasons = reasonsAsync.maybeWhen(data: (d) => d, orElse: () => null);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: context.txBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.txBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Why do you want to cancel?',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: context.txText,
                  ),
                ),
              ),
            ),
            Flexible(
              child: reasons == null
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      children: [
                        for (final reason in reasons)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _ReasonTile(
                              title: reason.title,
                              isSelected: _selected?.id == reason.id,
                              onTap: () => setState(() => _selected = reason),
                            ),
                          ),
                        if (_selected?.requiresNote == true)
                          Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 4),
                            child: TextField(
                              controller: _noteController,
                              maxLength: 200,
                              maxLines: 3,
                              minLines: 2,
                              onChanged: (_) => setState(() {}),
                              style: TextStyle(fontSize: 15, color: context.txText),
                              decoration: InputDecoration(
                                hintText: 'Tell us what happened',
                                hintStyle: TextStyle(color: context.txMuted),
                                counterText: '',
                                filled: true,
                                fillColor: context.txCard,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: context.txBorder),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: context.txBorder),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.primary, width: 1.4),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _canSubmit ? _submit : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        disabledBackgroundColor: context.txBorder,
                        foregroundColor: Colors.white,
                        disabledForegroundColor: context.txMuted,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text(
                        'Cancel ride',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        'Keep ride',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.txText,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReasonTile extends StatelessWidget {
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _ReasonTile({
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brand = AppColors.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        decoration: BoxDecoration(
          color: isSelected ? brand.withValues(alpha: 0.10) : context.txCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? brand : context.txBorder,
            width: isSelected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 22,
              color: isSelected ? brand : context.txMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: context.txText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
