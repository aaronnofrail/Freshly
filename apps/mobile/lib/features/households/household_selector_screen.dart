import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import 'household_provider.dart';

/// Lists user households, supports switching active context, creating, and joining.
class HouseholdSelectorScreen extends ConsumerWidget {
  const HouseholdSelectorScreen({super.key});

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    var timezone = 'UTC';
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Create Household'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Household Name',
                      ),
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? 'Enter at least 2 characters.'
                          : null,
                    ),
                    const SizedBox(height: FreshlySpacing.s3),
                    DropdownButtonFormField<String>(
                      initialValue: timezone,
                      decoration: const InputDecoration(labelText: 'Timezone'),
                      items: const [
                        DropdownMenuItem(value: 'UTC', child: Text('UTC')),
                        DropdownMenuItem(
                          value: 'America/New_York',
                          child: Text('America/New_York'),
                        ),
                        DropdownMenuItem(
                          value: 'America/Los_Angeles',
                          child: Text('America/Los_Angeles'),
                        ),
                        DropdownMenuItem(
                          value: 'Europe/London',
                          child: Text('Europe/London'),
                        ),
                        DropdownMenuItem(
                          value: 'Asia/Jakarta',
                          child: Text('Asia/Jakarta'),
                        ),
                        DropdownMenuItem(
                          value: 'Asia/Singapore',
                          child: Text('Asia/Singapore'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => timezone = v);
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
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );

    if (created == true) {
      final h = await ref.read(householdProvider.notifier).createHousehold(
            name: nameCtrl.text.trim(),
            timezone: timezone,
          );
      if (h != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Switched to ${h.name}.')),
        );
      }
    }
    nameCtrl.dispose();
  }

  Future<void> _showJoinDialog(BuildContext context, WidgetRef ref) async {
    final tokenCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Join Household'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: tokenCtrl,
              decoration: const InputDecoration(
                labelText: 'Invitation Token',
                hintText: 'Enter invitation token',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Invitation token is required.'
                  : null,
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
              child: const Text('Join'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      final ok = await ref
          .read(householdProvider.notifier)
          .acceptInvitation(tokenCtrl.text.trim());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Joined household successfully.'
                  : (ref.read(householdProvider).errorMessage ??
                      'Could not accept invitation.'),
            ),
          ),
        );
      }
    }
    tokenCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(householdProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Households'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh households',
            onPressed: () =>
                ref.read(householdProvider.notifier).loadHouseholds(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(FreshlySpacing.s4),
        children: [
          if (state.fromCache)
            Padding(
              padding: const EdgeInsets.only(bottom: FreshlySpacing.s3),
              child: FreshlyCard(
                backgroundColor: FreshlyColors.warningSurface,
                borderColor: FreshlyColors.warningBorder,
                child: Text(
                  'Offline — displaying cached households.',
                  style: textTheme.bodySmall?.copyWith(
                    color: FreshlyColors.warningText,
                  ),
                ),
              ),
            ),
          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: FreshlySpacing.s3),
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
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () => _showCreateDialog(context, ref),
                  icon: const Icon(Icons.add_home_outlined),
                  label: const Text('Create'),
                ),
              ),
              const SizedBox(width: FreshlySpacing.s3),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () => _showJoinDialog(context, ref),
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('Join Invite'),
                ),
              ),
            ],
          ),
          const SizedBox(height: FreshlySpacing.s5),
          if (state.isLoading && state.households.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(FreshlySpacing.s8),
                child: CircularProgressIndicator(),
              ),
            )
          else if (state.households.isEmpty)
            FreshlyEmptyState(
              icon: Icons.home_outlined,
              title: 'No households yet',
              message:
                  'Create a household or join an existing one using an invitation token.',
              primaryLabel: 'Create Household',
              onPrimary: () => _showCreateDialog(context, ref),
            )
          else
            ...state.households.map((household) {
              final isActive = household.id == state.activeHouseholdId;
              return Padding(
                padding: const EdgeInsets.only(bottom: FreshlySpacing.s3),
                child: FreshlyCard(
                  borderColor:
                      isActive ? FreshlyColors.primary : FreshlyColors.border,
                  backgroundColor: isActive
                      ? FreshlyColors.primaryLight.withValues(alpha: 0.35)
                      : FreshlyColors.surface,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(household.name,
                                    style: textTheme.titleMedium),
                                const SizedBox(height: 2),
                                Text(
                                  '${household.timezone} • ${household.myRole?.label ?? 'Member'}'
                                  '${household.memberCount != null ? ' • ${household.memberCount} member(s)' : ''}',
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (isActive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: FreshlySpacing.s2,
                                vertical: 4,
                              ),
                              decoration: const BoxDecoration(
                                color: FreshlyColors.primary,
                                borderRadius: FreshlyRadii.controlSmRadius,
                              ),
                              child: const Text(
                                'Active',
                                style: TextStyle(
                                  color: FreshlyColors.textOnPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: FreshlySpacing.s3),
                      Wrap(
                        spacing: FreshlySpacing.s2,
                        runSpacing: FreshlySpacing.s2,
                        children: [
                          if (!isActive)
                            ElevatedButton(
                              onPressed: () async {
                                await ref
                                    .read(householdProvider.notifier)
                                    .selectHousehold(household.id);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Active household switched to ${household.name}.',
                                      ),
                                    ),
                                  );
                                  context.go('/dashboard');
                                }
                              },
                              child: const Text('Switch To'),
                            )
                          else
                            OutlinedButton(
                              onPressed: () => context.go('/dashboard'),
                              child: const Text('Open Dashboard'),
                            ),
                          TextButton.icon(
                            onPressed: () =>
                                context.push('/households/${household.id}'),
                            icon: const Icon(Icons.group_outlined, size: 18),
                            label: const Text('Members & Invites'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
