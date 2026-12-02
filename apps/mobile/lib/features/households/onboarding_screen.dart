import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../auth/auth_provider.dart';
import 'household_provider.dart';

/// Post-authentication onboarding to create or join a household.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _createFormKey = GlobalKey<FormState>();
  final _joinFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _tokenController = TextEditingController();
  String _selectedTimezone = 'UTC';
  int _modeIndex = 0; // 0 = Create, 1 = Join

  static const List<String> _commonTimezones = [
    'UTC',
    'America/New_York',
    'America/Chicago',
    'America/Denver',
    'America/Los_Angeles',
    'Europe/London',
    'Europe/Berlin',
    'Asia/Jakarta',
    'Asia/Singapore',
    'Asia/Tokyo',
    'Australia/Sydney',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _createHousehold() async {
    if (!(_createFormKey.currentState?.validate() ?? false)) return;
    final created = await ref.read(householdProvider.notifier).createHousehold(
          name: _nameController.text.trim(),
          timezone: _selectedTimezone,
        );
    if (created != null && mounted) {
      context.go('/dashboard');
    }
  }

  Future<void> _joinHousehold() async {
    if (!(_joinFormKey.currentState?.validate() ?? false)) return;
    final ok = await ref
        .read(householdProvider.notifier)
        .acceptInvitation(_tokenController.text.trim());
    if (ok && mounted) {
      context.go('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    final householdState = ref.watch(householdProvider);
    final authState = ref.watch(authProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Set Up Household'),
        actions: [
          TextButton(
            onPressed: () => ref.read(authProvider.notifier).logout(),
            child: const Text('Sign Out'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(FreshlySpacing.s6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Welcome${authState.user != null ? ', ${authState.user!.displayName}' : ''}',
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: FreshlySpacing.s2),
              Text(
                'Freshly organizes food inventory by household. Create a new household or join an existing one with an invitation token. Camera access is optional — manual entry always works.',
                style: textTheme.bodyMedium?.copyWith(
                  color: FreshlyColors.textSecondary,
                ),
              ),
              const SizedBox(height: FreshlySpacing.s5),
              if (householdState.errorMessage != null) ...[
                FreshlyCard(
                  backgroundColor: FreshlyColors.errorSurface,
                  borderColor: FreshlyColors.errorBorder,
                  child: Text(
                    householdState.errorMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: FreshlyColors.error,
                    ),
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s4),
              ],
              if (householdState.households.isNotEmpty) ...[
                Text('Your existing households', style: textTheme.titleMedium),
                const SizedBox(height: FreshlySpacing.s2),
                ...householdState.households.map(
                  (h) => Padding(
                    padding: const EdgeInsets.only(bottom: FreshlySpacing.s2),
                    child: FreshlyCard(
                      onTap: () async {
                        await ref
                            .read(householdProvider.notifier)
                            .selectHousehold(h.id);
                        if (context.mounted) context.go('/dashboard');
                      },
                      child: Row(
                        children: [
                          const Icon(
                            Icons.home_outlined,
                            color: FreshlyColors.primary,
                          ),
                          const SizedBox(width: FreshlySpacing.s3),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(h.name, style: textTheme.titleSmall),
                                Text(
                                  h.timezone,
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s4),
              ],
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 0,
                    label: Text('Create Household'),
                    icon: Icon(Icons.add_home_outlined),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text('Join Invitation'),
                    icon: Icon(Icons.mail_outline),
                  ),
                ],
                selected: {_modeIndex},
                onSelectionChanged: (selection) {
                  setState(() => _modeIndex = selection.first);
                },
              ),
              const SizedBox(height: FreshlySpacing.s5),
              if (_modeIndex == 0)
                FreshlyCard(
                  child: Form(
                    key: _createFormKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Create a new household',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: FreshlySpacing.s3),
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Household Name',
                            hintText: 'e.g. Maple Street Kitchen',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().length < 2) {
                              return 'Enter a household name (at least 2 characters).';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: FreshlySpacing.s4),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedTimezone,
                          decoration: const InputDecoration(
                            labelText: 'Timezone',
                          ),
                          items: _commonTimezones
                              .map(
                                (tz) => DropdownMenuItem(
                                  value: tz,
                                  child: Text(tz),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _selectedTimezone = value);
                            }
                          },
                        ),
                        const SizedBox(height: FreshlySpacing.s5),
                        ElevatedButton(
                          onPressed: householdState.isLoading
                              ? null
                              : _createHousehold,
                          child: householdState.isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: FreshlyColors.textOnPrimary,
                                  ),
                                )
                              : const Text('Create & Continue'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                FreshlyCard(
                  child: Form(
                    key: _joinFormKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Join with invitation token',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: FreshlySpacing.s3),
                        TextFormField(
                          controller: _tokenController,
                          decoration: const InputDecoration(
                            labelText: 'Invitation Token',
                            hintText: 'Paste the token shared by a household owner',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter an invitation token.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: FreshlySpacing.s5),
                        ElevatedButton(
                          onPressed:
                              householdState.isLoading ? null : _joinHousehold,
                          child: householdState.isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: FreshlyColors.textOnPrimary,
                                  ),
                                )
                              : const Text('Accept Invitation'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
