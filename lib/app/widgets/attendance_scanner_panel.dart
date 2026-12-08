import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';
import '../theme/top_gym_theme.dart';

/// Keyboard-wedge readers cannot be enumerated separately from keyboards.
/// Report input focus, never claim a physically connected USB scanner.
class AttendanceScannerPanel extends StatelessWidget {
  const AttendanceScannerPanel({
    super.key,
    required this.focused,
    required this.error,
    required this.sidebarColor,
    required this.onActivate,
    required this.onCamera,
  });
  final bool focused;
  final bool error;
  final int sidebarColor;
  final VoidCallback onActivate;
  final VoidCallback onCamera;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = theme.colorScheme.primary;
    final base = sidebarColor == 0
        ? TopGymColors.sidebarNavy
        : Color(sidebarColor);
    final dark = Color.lerp(base, Colors.black, .45)!;
    final status = error
        ? L10n.tr(context, 'codeNotRecognized19c209')
        : focused
        ? L10n.tr(context, 'inputActiveUsbConnectionUnverified68ca5e')
        : L10n.tr(context, 'scannerNotActivated914ae2');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('attendance-camera-card'),
        onTap: onCamera,
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          key: const ValueKey('attendance-scanner-panel'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color.lerp(dark, brand, .18)!, dark],
            ),
            border: Border.all(color: brand.withValues(alpha: .25)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: .09),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .12),
                  ),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 32,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                L10n.tr(context, 'scanQrBarcode2d9d96'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                L10n.tr(context, 'clickTheCardToOpenThe4acff8'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 14),
              Semantics(
                key: const ValueKey('attendance-usb-scanner-status'),
                liveRegion: true,
                child: Text(
                  status,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: error ? Colors.red.shade200 : Colors.white70,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('attendance-scanner-activate'),
                onPressed: onActivate,
                icon: const Icon(Icons.center_focus_strong, size: 18),
                label: Text(L10n.tr(context, 'usbReaderManualInput3af373')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AttendanceUsbScanDialog extends StatefulWidget {
  const AttendanceUsbScanDialog({super.key, required this.onCamera});
  final VoidCallback onCamera;
  @override
  State<AttendanceUsbScanDialog> createState() =>
      _AttendanceUsbScanDialogState();
}

class _AttendanceUsbScanDialogState extends State<AttendanceUsbScanDialog> {
  final controller = TextEditingController();
  bool delivered = false;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void submit() {
    final value = controller.text.trim();
    if (delivered || value.isEmpty) return;
    delivered = true;
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(L10n.tr(context, 'scanMemberCardf9b727')),
    content: SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(L10n.tr(context, 'waitingForInputScanTheCode2acb1f')),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('attendance-usb-input'),
            controller: controller,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: L10n.tr(context, 'memberCodeQrc4a758'),
              prefixIcon: Icon(Icons.qr_code),
            ),
            onSubmitted: (_) => submit(),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('attendance-camera-scan'),
            onPressed: () {
              Navigator.pop(context);
              widget.onCamera();
            },
            icon: const Icon(Icons.videocam_outlined),
            label: Text(L10n.tr(context, 'useAvailableCamerad5fcf0')),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L10n.tr(context, 'cancele776b0')),
      ),
      FilledButton(
        onPressed: submit,
        child: Text(L10n.tr(context, 'readCodeaa0793')),
      ),
    ],
  );
}
