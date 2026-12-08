import 'package:flutter/material.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import 'package:flutter/services.dart';
import '../../../app/theme/top_gym_motion.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../domain/store_rules.dart';

String storeError(BuildContext context, Object error) =>
    L10n.tr(context, error is StoreFailure ? error.key : 'storeFailed');

class StorePanel extends StatelessWidget {
  const StorePanel({
    super.key,
    required this.child,
    this.padding = 16,
    this.tonal = false,
  });
  final Widget child;
  final double padding;
  final bool tonal;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: tonal ? c.surfaceContainerLow : c.surface,
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        border: Border.all(color: c.outlineVariant),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Consistent section hierarchy for Store pages and all their dialogs.
class StoreSectionHeading extends StatelessWidget {
  const StoreSectionHeading({
    super.key,
    required this.title,
    this.icon = Icons.view_agenda_outlined,
    this.subtitle,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: TopGymSpacing.base),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(TopGymRadius.medium),
            ),
            child: Icon(icon, size: 19, color: c.primary),
          ),
          const SizedBox(width: TopGymSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: c.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class StoreValue extends StatelessWidget {
  const StoreValue({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
  });
  final String label, value;
  final bool emphasize;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: TopGymSpacing.xs),
        Text(
          value,
          style:
              (emphasize
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.bodyMedium)
                  ?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class StoreBadge extends StatelessWidget {
  const StoreBadge({
    super.key,
    required this.label,
    this.positive = false,
    this.warning = false,
  });
  final String label;
  final bool positive, warning;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme,
        dark = Theme.of(context).brightness == Brightness.dark;
    final color = positive
        ? TopGymSemanticColors.subscriptionStatus('active', dark: dark)
        : warning
        ? TopGymSemanticColors.subscriptionStatus('expiring', dark: dark)
        : c.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class StoreActionButton extends StatelessWidget {
  const StoreActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 40),
        maximumSize: const Size(44, 44),
        backgroundColor: c.surfaceContainerLow,
        foregroundColor: c.onSurfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TopGymRadius.medium),
          side: BorderSide(color: c.outlineVariant),
        ),
      ),
    );
  }
}

class StoreMetricGrid extends StatelessWidget {
  const StoreMetricGrid({
    super.key,
    required this.children,
    this.minimumWidth = 190,
  });
  final List<Widget> children;
  final double minimumWidth;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (children.isEmpty) return const SizedBox.shrink();
      final columns = ((box.maxWidth + 12) / (minimumWidth + 12)).floor().clamp(
        1,
        children.length.clamp(1, 6),
      );
      final width = (box.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class StoreEmptyState extends StatelessWidget {
  const StoreEmptyState({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      vertical: TopGymSpacing.xl,
      horizontal: TopGymSpacing.base,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.inbox_outlined,
          size: 32,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: TopGymSpacing.md),
        Text(
          L10n.tr(context, 'storeEmpty'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}

class StoreFilterRow extends StatelessWidget {
  const StoreFilterRow({super.key, required this.label, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final caption = Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
      if (box.maxWidth < 360) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [caption, const SizedBox(height: 4), child],
        );
      }
      return Row(
        children: [
          SizedBox(width: 84, child: caption),
          const SizedBox(width: 8),
          Expanded(child: child),
        ],
      );
    },
  );
}

Future<bool> storeConfirm(
  BuildContext context, {
  String key = 'storeConfirmBody',
}) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: TopGymMotion.dialogStyle(context),
      builder: (c) => AlertDialog(
        title: Text(L10n.tr(c, 'storeConfirm')),
        content: Text(L10n.tr(c, key)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(L10n.tr(c, 'storeCancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(L10n.tr(c, 'storeSave')),
          ),
        ],
      ),
    ) ??
    false;

Future<T?> storeForm<T>(
  BuildContext context, {
  required String title,
  required Widget Function(StoreFormState<T>) builder,
  required Future<T> Function() save,
  double width = 780,
  String? openedEvent,
  String? guidedWorkflowId,
  String? saveTargetId,
  AppRouteId? saveTargetRoute,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<T>(
    context: context,
    barrierDismissible: false,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    animationStyle: TopGymMotion.dialogStyle(context),
    builder: (_) => StoreForm<T>(
      title: title,
      body: builder,
      save: save,
      width: width,
      saveTargetId: saveTargetId,
      saveTargetRoute: saveTargetRoute,
    ),
  );
  final resultFuture = navigator.push(route);
  if (openedEvent != null) {
    AssistantWorkflowRuntime.session.completeEvent(openedEvent);
  }
  final result = await resultFuture;
  if (result == null &&
      guidedWorkflowId != null &&
      AssistantWorkflowRuntime.session.workflow?.id == guidedWorkflowId) {
    AssistantWorkflowRuntime.session.cancel();
  }
  // A popped route can still build during its reverse transition. Do not let
  // callers dispose their field controllers until the overlay is removed.
  await route.completed;
  return result;
}

class StoreForm<T> extends StatefulWidget {
  const StoreForm({
    super.key,
    required this.title,
    required this.body,
    required this.save,
    required this.width,
    this.saveTargetId,
    this.saveTargetRoute,
  });
  final String title;
  final Widget Function(StoreFormState<T>) body;
  final Future<T> Function() save;
  final double width;
  final String? saveTargetId;
  final AppRouteId? saveTargetRoute;
  @override
  StoreFormState<T> createState() => StoreFormState<T>();
}

class StoreFormState<T> extends State<StoreForm<T>> {
  final formKey = GlobalKey<FormState>();
  bool busy = false, dirty = false;
  String? error;
  void changed() {
    if (mounted) setState(() => dirty = true);
  }

  Future<void> close() async {
    if (busy) return;
    if (dirty && !await storeConfirm(context, key: 'storeDiscard')) return;
    if (mounted) Navigator.pop(context);
  }

  Future<void> submit() async {
    if (busy || !formKey.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.save();
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = storeError(context, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final saveButton = FilledButton.icon(
      onPressed: busy ? null : submit,
      icon: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.check_rounded),
      label: Text(L10n.tr(context, 'storeSave')),
    );
    final saveTargetId = widget.saveTargetId;
    final saveTargetRoute = widget.saveTargetRoute;
    final saveControl = saveTargetId == null || saveTargetRoute == null
        ? saveButton
        : GuideTarget(
            id: saveTargetId,
            route: saveTargetRoute,
            explanationAr: 'يحفظ باستخدام معاملة المتجر والتحقق الحاليين.',
            explanationEn:
                'Saves through the existing store transaction and validation.',
            child: saveButton,
          );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
      child: PopScope(
        canPop: !busy && !dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) close();
        },
        child: Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widget.width,
              maxHeight: MediaQuery.sizeOf(context).height - 48,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: c.surfaceContainerLow,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(TopGymRadius.modal),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                  child: Row(
                    children: [
                      Icon(Icons.edit_note_rounded, color: c.primary, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        tooltip: L10n.tr(context, 'storeClose'),
                        onPressed: busy ? null : close,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: c.outlineVariant),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: formKey,
                      onChanged: () {
                        dirty = true;
                      },
                      child: AbsorbPointer(
                        absorbing: busy,
                        child: widget.body(this),
                      ),
                    ),
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Text(error!, style: TextStyle(color: c.error)),
                  ),
                Divider(height: 1, color: c.outlineVariant),
                Container(
                  decoration: BoxDecoration(
                    color: c.surfaceContainerLow,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(TopGymRadius.modal),
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: busy ? null : close,
                        child: Text(L10n.tr(context, 'storeCancel')),
                      ),
                      const SizedBox(width: 12),
                      saveControl,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget storeFields(List<Widget> children) => LayoutBuilder(
  builder: (context, box) {
    final width = box.maxWidth < 580 ? box.maxWidth : (box.maxWidth - 16) / 2;
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: [
        for (final child in children)
          if (!(child is SizedBox && child.width == 0 && child.height == 0))
            SizedBox(width: width, child: child),
      ],
    );
  },
);
Widget storeField(
  BuildContext c,
  String key,
  TextEditingController controller, {
  bool required = false,
  bool money = false,
  bool integer = false,
  int lines = 1,
  bool readOnly = false,
  ValueChanged<String>? onChanged,
}) => TextFormField(
  controller: controller,
  autovalidateMode: AutovalidateMode.onUserInteraction,
  readOnly: readOnly,
  minLines: lines,
  maxLines: lines,
  inputFormatters: money ? const [CurrencyInputFormatter()] : null,
  keyboardType: money || integer ? TextInputType.number : TextInputType.text,
  decoration: InputDecoration(
    labelText: L10n.tr(c, key),
    alignLabelWithHint: true,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    filled: true,
    fillColor: readOnly
        ? Theme.of(c).colorScheme.surfaceContainerLow
        : Theme.of(c).colorScheme.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
  ),
  validator: (v) {
    if (required && (v ?? '').trim().isEmpty) {
      return L10n.tr(c, 'storeInvalidText');
    }
    if (money && storeMinor(v ?? '') == null) {
      return L10n.tr(c, 'storeInvalidMoney');
    }
    if (integer && int.tryParse(v ?? '') == null) {
      return L10n.tr(c, 'storeInvalidLine');
    }
    return null;
  },
  onChanged: onChanged,
);
Widget storeSelect(
  BuildContext c,
  String key,
  String? value,
  Map<String, String> options,
  ValueChanged<String?> changed, {
  bool required = false,
}) => DropdownButtonFormField<String>(
  initialValue: options.containsKey(value) ? value : null,
  isExpanded: true,
  decoration: InputDecoration(
    labelText: L10n.tr(c, key),
    floatingLabelBehavior: FloatingLabelBehavior.always,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
  ),
  items: [
    for (final e in options.entries)
      DropdownMenuItem(
        value: e.key,
        child: Text(e.value, overflow: TextOverflow.ellipsis),
      ),
  ],
  validator: (v) => required && (v == null || v.isEmpty)
      ? L10n.tr(c, 'storeInvalidText')
      : null,
  onChanged: changed,
);

class StoreGrid extends StatelessWidget {
  const StoreGrid({super.key, required this.children, this.maxColumns = 3});
  final List<Widget> children;
  final int maxColumns;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, b) {
      final cols =
          (b.maxWidth >= 1150
                  ? 3
                  : b.maxWidth >= 700
                  ? 2
                  : 1)
              .clamp(1, maxColumns);
      final width = (b.maxWidth - 16 * (cols - 1)) / cols;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
