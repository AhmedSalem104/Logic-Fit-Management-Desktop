import 'package:flutter/material.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../data/store_repository.dart';
import 'store_components.dart';

Future<String?> reverseStorePayment(
  BuildContext context,
  StoreRepository repo,
  String movementId,
) async {
  final reason = TextEditingController(),
      due = TextEditingController(),
      op = StoreRepository.uuid.v4();
  try {
    return await storeForm(
      context,
      title: L10n.tr(context, 'storePaymentReversal'),
      builder: (s) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(L10n.tr(context, 'storeCannotReverse')),
          const SizedBox(height: 16),
          storeField(context, 'storeReason', reason, required: true),
          const SizedBox(height: 16),
          TextFormField(
            controller: due,
            readOnly: true,
            decoration: InputDecoration(
              labelText: L10n.tr(context, 'storeDue'),
              suffixIcon: const Icon(Icons.calendar_month),
            ),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime.now(),
                lastDate: DateTime(2100),
                initialDate: DateTime.now(),
              );
              if (date != null) {
                due.text = date.toIso8601String().substring(0, 10);
                s.changed();
              }
            },
          ),
        ],
      ),
      save: () => repo.reversePayment(
        operationId: op,
        movementId: movementId,
        dueDate: due.text,
        reason: reason.text,
      ),
    );
  } finally {
    reason.dispose();
    due.dispose();
  }
}
