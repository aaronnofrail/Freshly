import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../auth/auth_provider.dart';
import 'household_management_provider.dart';

/// Household detail, member roles, and invitation management screen.
class HouseholdDetailScreen extends ConsumerWidget {
  const HouseholdDetailScreen({super.key, required this.householdId});

  final String householdId;

  Future<void> _showInviteDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final emailCtrl = TextEditingController();
    var role = HouseholdRole.member;
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text('Invite Member'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Invitee Email',
                      hintText: 'member@example.com',
                    ),
                    validator: (v) {
                      final trimmed = v?.trim() ?? '';
                      if (trimmed.isEmpty || !trimmed.contains('@')) {
                        return 'Enter a valid email address.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: FreshlySpacing.s3),
                  DropdownButtonFormField<HouseholdRole>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: HouseholdRole.values
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(r.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => role = v);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.of(dialogContext).pop(true);
                  }
                },
                child: const Text('Send Invite'),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed == true) {
      final ok = await ref
          .read(householdDetailProvider(householdId).notifier)
          .inviteMember(email: emailCtrl.text.trim(), role: role);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Invitation created.'
                  : (ref.read(householdDetailProvider(householdId)).errorMessage ??
                      'Failed to invite member.'),
            ),
          ),
        );
      }
    }
    emailCtrl.dispose();
  }

  Future<void> _showEditDialog(
    BuildContext context,
    WidgetRef ref,
    String currentName,
    String currentTimezone,
  ) async {
    final nameCtrl = TextEditingController(text: currentName);
    final tzCtrl = TextEditingController(text: currentTimezone);
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Household'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Household Name'),
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Enter at least 2 characters.'
                    : null,
              ),
              const SizedBox(height: FreshlySpacing.s3),
              TextFormField(
                controller: tzCtrl,
                decoration: const InputDecoration(labelText: 'Timezone'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Timezone is required.'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(householdDetailProvider(householdId).notifier)
          .updateDetails(
            name: nameCtrl.text.trim(),
            timezone: tzCtrl.text.trim(),
          );
    }
    nameCtrl.dispose();
    tzCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(householdDetailProvider(householdId));
    final currentUserId = ref.watch(authProvider).user?.id;
    final textTheme = Theme.of(context).textTheme;
    final household = state.household;
    final isOwner = household?.isOwner ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(household?.name ?? 'Household'),
        actions: [
          if (isOwner && household != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit household',
              onPressed: () => _showEditDialog(
                context,
                ref,
                household.name,
                household.timezone,
              ),
            ),
        ],
      ),
      body: state.isLoading && household == null
          ? const Center(child: CircularProgressIndicator())
          : state.errorMessage != null && household == null
              ? FreshlyErrorState(
                  message: state.errorMessage!,
                  onRetry: () => ref
                      .read(householdDetailProvider(householdId).notifier)
                      .load(),
                )
              : RefreshIndicator(
                  onRefresh: () => ref
                      .read(householdDetailProvider(householdId).notifier)
                      .load(),
                  child: ListView(
                    padding: const EdgeInsets.all(FreshlySpacing.s4),
                    children: [
                      if (state.errorMessage != null)
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: FreshlySpacing.s3),
                          child: FreshlyCard(
                            backgroundColor: FreshlyColors.errorSurface,
                            borderColor: FreshlyColors.errorBorder,
                            child: Text(
                              state.errorMessage!,
                              style: textTheme.bodySmall?.copyWith(
                                color: FreshlyColors.error,
                              ),
                            ),
                          ),
                        ),
                      if (household != null)
                        FreshlyCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(household.name, style: textTheme.titleLarge),
                              const SizedBox(height: FreshlySpacing.s2),
                              FreshlyMetadataRow(
                                label: 'Timezone',
                                value: household.timezone,
                              ),
                              FreshlyMetadataRow(
                                label: 'Your Role',
                                value: household.myRole?.label ?? 'Member',
                              ),
                              FreshlyMetadataRow(
                                label: 'Status',
                                value: household.status.label,
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: FreshlySpacing.s5),
                      FreshlySectionHeader(
                        title: 'Members (${state.members.length})',
                        actionLabel: isOwner ? 'Invite' : null,
                        onAction: isOwner
                            ? () => _showInviteDialog(context, ref)
                            : null,
                      ),
                      const SizedBox(height: FreshlySpacing.s2),
                      ...state.members.map((member) {
                        final isSelf = member.userId == currentUserId;
                        return Padding(
                          padding:
                              const EdgeInsets.only(bottom: FreshlySpacing.s2),
                          child: FreshlyCard(
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: FreshlyColors.primaryLight,
                                  child: Text(
                                    (member.displayName ?? member.email ?? 'M')
                                        .substring(0, 1)
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      color: FreshlyColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: FreshlySpacing.s3),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${member.displayName ?? 'Member'}${isSelf ? ' (You)' : ''}',
                                        style: textTheme.titleSmall,
                                      ),
                                      if (member.email != null)
                                        Text(
                                          member.email!,
                                          style: textTheme.bodySmall,
                                        ),
                                      Text(
                                        '${member.role.label} • ${member.membershipStatus.label}',
                                        style: textTheme.labelMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                if (isOwner && !isSelf)
                                  PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      final notifier = ref.read(
                                        householdDetailProvider(householdId)
                                            .notifier,
                                      );
                                      if (action == 'toggle_role') {
                                        final newRole =
                                            member.role == HouseholdRole.owner
                                                ? HouseholdRole.member
                                                : HouseholdRole.owner;
                                        await notifier.updateMemberRole(
                                          userId: member.userId,
                                          role: newRole,
                                        );
                                      } else if (action == 'remove') {
                                        await notifier
                                            .removeMember(member.userId);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                        value: 'toggle_role',
                                        child: Text(
                                          member.role == HouseholdRole.owner
                                              ? 'Demote to Member'
                                              : 'Promote to Owner',
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'remove',
                                        child: Text('Remove Member'),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                      if (isOwner) ...[
                        const SizedBox(height: FreshlySpacing.s5),
                        FreshlySectionHeader(
                          title: 'Invitations (${state.invitations.length})',
                          actionLabel: 'New Invite',
                          onAction: () => _showInviteDialog(context, ref),
                        ),
                        const SizedBox(height: FreshlySpacing.s2),
                        if (state.invitations.isEmpty)
                          FreshlyCard(
                            child: Text(
                              'No invitations created yet.',
                              style: textTheme.bodySmall,
                            ),
                          )
                        else
                          ...state.invitations.map(
                            (inv) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: FreshlySpacing.s2,
                              ),
                              child: FreshlyCard(
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            inv.invitedEmail,
                                            style: textTheme.titleSmall,
                                          ),
                                          Text(
                                            '${inv.role.label} • ${inv.status.label}',
                                            style: textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (inv.status == InvitationStatus.pending)
                                      TextButton(
                                        onPressed: state.isMutating
                                            ? null
                                            : () => ref
                                                .read(
                                                  householdDetailProvider(
                                                    householdId,
                                                  ).notifier,
                                                )
                                                .revokeInvitation(inv.id),
                                        child: const Text('Revoke'),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: FreshlySpacing.s6),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: FreshlyColors.error,
                            side: const BorderSide(
                              color: FreshlyColors.errorBorder,
                            ),
                          ),
                          onPressed: state.isMutating
                              ? null
                              : () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Archive Household?'),
                                      content: const Text(
                                        'Archiving hides this household from active views.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(ctx).pop(false),
                                          child: const Text('Cancel'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () =>
                                              Navigator.of(ctx).pop(true),
                                          child: const Text('Archive'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirm == true) {
                                    final ok = await ref
                                        .read(
                                          householdDetailProvider(householdId)
                                              .notifier,
                                        )
                                        .archiveHousehold();
                                    if (ok && context.mounted) {
                                      context.go('/households');
                                    }
                                  }
                                },
                          icon: const Icon(Icons.archive_outlined),
                          label: const Text('Archive Household'),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }
}
