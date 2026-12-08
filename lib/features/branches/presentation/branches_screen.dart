import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../security/local_auth_service.dart';
import 'branches_settings_panel.dart';

/// A standalone workspace for the existing authenticated branch workflows.
/// Access and mutations remain validated by BranchRepository.
class BranchesScreen extends ConsumerWidget {
  const BranchesScreen({super.key, required this.actorId, required this.role});

  final String actorId;
  final StaffRole role;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SafeArea(
    child: Padding(
      padding: EdgeInsets.all(
        MediaQuery.sizeOf(context).width < 900
            ? TopGymSpacing.base
            : TopGymSpacing.xl,
      ),
      child: BranchesSettingsPanel(
        actorId: actorId,
        isOwner: role == StaffRole.owner,
        activeBranchId: ref.watch(branchSessionProvider).activeBranchId,
      ),
    ),
  );
}
