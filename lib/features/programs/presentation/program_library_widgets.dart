import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../app/services/training_image_storage.dart';

class TrainingLibraryImage extends StatefulWidget {
  const TrainingLibraryImage({
    super.key,
    required this.path,
    this.width = 92,
    this.height = 72,
    this.borderRadius = 10,
  });

  final String? path;
  final double width;
  final double height;
  final double borderRadius;

  @override
  State<TrainingLibraryImage> createState() => _TrainingLibraryImageState();
}

class _TrainingLibraryImageState extends State<TrainingLibraryImage> {
  late Future<Uint8List?> _image;

  @override
  void initState() {
    super.initState();
    _image = _read(widget.path);
  }

  @override
  void didUpdateWidget(covariant TrainingLibraryImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _image = _read(widget.path);
  }

  Future<Uint8List?> _read(String? path) async {
    if (path == null || path.trim().isEmpty) return null;
    try {
      return await TrainingImageStorage.local().read(path);
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(widget.borderRadius),
    child: SizedBox(
      width: widget.width,
      height: widget.height,
      child: FutureBuilder<Uint8List?>(
        future: _image,
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes != null) {
            return Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            );
          }
          final colors = Theme.of(context).colorScheme;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              border: Border.all(color: colors.outlineVariant),
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
            child: Icon(
              Icons.image_not_supported_outlined,
              color: colors.onSurfaceVariant,
              size: 21,
            ),
          );
        },
      ),
    ),
  );
}

class ProgramStatusBadge extends StatelessWidget {
  const ProgramStatusBadge({
    super.key,
    required this.label,
    required this.status,
  });
  final String label;
  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (status) {
      'active' => const Color(0xff13805c),
      'completed' => const Color(0xff2866a8),
      'stopped' => scheme.error,
      _ => scheme.onSurfaceVariant,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class ProgramPanel extends StatelessWidget {
  const ProgramPanel({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.all(16),
    this.expandChild = false,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final bool expandChild;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final titleWidget = Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          );
          final compact = constraints.maxWidth < 1080;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (trailing == null)
                titleWidget
              else if (compact) ...[
                titleWidget,
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: SizedBox(width: constraints.maxWidth, child: trailing),
                ),
              ] else
                Row(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * .3,
                      ),
                      child: titleWidget,
                    ),
                    const Spacer(),
                    Flexible(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: trailing,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              if (expandChild) Expanded(child: child) else child,
            ],
          );
        },
      ),
    );
  }
}

class ProgramWorkspaceDivider extends StatelessWidget {
  const ProgramWorkspaceDivider({
    super.key,
    required this.onDrag,
    required this.onReset,
  });

  final ValueChanged<double> onDrag;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.resizeColumn,
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: (details) => onDrag(details.delta.dx),
      onDoubleTap: onReset,
      child: SizedBox(
        width: 8,
        child: Center(
          child: Container(
            width: 2,
            height: 42,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
      ),
    ),
  );
}
