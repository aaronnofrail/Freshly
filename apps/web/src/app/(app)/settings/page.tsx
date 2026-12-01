'use client';

import React, { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { Bell, CheckCircle2, Home, LogOut, Shield, User as UserIcon } from 'lucide-react';
import { authApi } from '@/lib/api/endpoints';
import {
  useNotificationPreferences,
  useUpdateNotificationPreferences,
  useUpdateUserProfile,
} from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useAuth, useHousehold, useToast } from '@/lib/providers/AppProviders';
import { notificationPreferencesSchema, updateProfileSchema } from '@/lib/validation/schemas';
import { formatDateOnly } from '@/lib/utils/format';
import { Button } from '@/components/ui/Button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { FormField, Input } from '@/components/ui/Field';
import { Modal } from '@/components/ui/Modal';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface ProfileFormValues {
  display_name: string;
}

interface PreferencesFormValues {
  in_app_enabled: boolean;
  push_enabled: boolean;
  expiry_attention_enabled: boolean;
  household_activity_enabled: boolean;
  scan_completed_enabled: boolean;
  reminder_lead_days: number;
  quiet_hours_start?: string;
  quiet_hours_end?: string;
}

export default function SettingsPage() {
  const router = useRouter();
  const { user, refreshUser, logout } = useAuth();
  const { activeHousehold } = useHousehold();
  const { pushToast } = useToast();

  const updateProfile = useUpdateUserProfile();
  const prefsQuery = useNotificationPreferences();
  const updatePrefs = useUpdateNotificationPreferences();

  const [revokeAllOpen, setRevokeAllOpen] = useState(false);
  const [isRevokingAll, setIsRevokingAll] = useState(false);

  const profileForm = useForm<ProfileFormValues>({
    resolver: zodResolver(updateProfileSchema),
    defaultValues: {
      display_name: user?.display_name ?? '',
    },
  });
  const { reset: resetProfile } = profileForm;
  const lastSyncedDisplayNameRef = useRef<string | undefined>(undefined);

  useEffect(() => {
    if (user?.display_name === undefined) return;
    if (lastSyncedDisplayNameRef.current === user.display_name) return;
    lastSyncedDisplayNameRef.current = user.display_name;
    resetProfile({ display_name: user.display_name });
  }, [user?.display_name, resetProfile]);

  const prefsForm = useForm<PreferencesFormValues>({
    resolver: zodResolver(notificationPreferencesSchema),
    defaultValues: {
      in_app_enabled: true,
      push_enabled: false,
      expiry_attention_enabled: true,
      household_activity_enabled: true,
      scan_completed_enabled: true,
      reminder_lead_days: 3,
      quiet_hours_start: '',
      quiet_hours_end: '',
    },
  });
  const { reset: resetPrefs } = prefsForm;
  const prefs = prefsQuery.data?.data;
  const lastSyncedPrefsKeyRef = useRef<string | null>(null);

  useEffect(() => {
    if (!prefs) return;
    const nextValues: PreferencesFormValues = {
      in_app_enabled: prefs.in_app_enabled,
      push_enabled: prefs.push_enabled,
      expiry_attention_enabled: prefs.expiry_attention_enabled,
      household_activity_enabled: prefs.household_activity_enabled,
      scan_completed_enabled: prefs.scan_completed_enabled,
      reminder_lead_days: prefs.reminder_lead_days,
      quiet_hours_start: prefs.quiet_hours_start ?? '',
      quiet_hours_end: prefs.quiet_hours_end ?? '',
    };
    const nextKey = JSON.stringify({ ...nextValues, updated_at: prefs.updated_at });
    if (lastSyncedPrefsKeyRef.current === nextKey) return;
    lastSyncedPrefsKeyRef.current = nextKey;
    resetPrefs(nextValues);
  }, [prefs, resetPrefs]);

  const handleSaveProfile = async (values: ProfileFormValues) => {
    try {
      await updateProfile.mutateAsync({
        display_name: values.display_name.trim(),
      });
      await refreshUser();
      pushToast({
        title: 'Profile updated',
        description: 'Your account display name was saved.',
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to update profile',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleSavePreferences = async (values: PreferencesFormValues) => {
    try {
      await updatePrefs.mutateAsync({
        in_app_enabled: values.in_app_enabled,
        push_enabled: values.push_enabled,
        expiry_attention_enabled: values.expiry_attention_enabled,
        household_activity_enabled: values.household_activity_enabled,
        scan_completed_enabled: values.scan_completed_enabled,
        reminder_lead_days: Number(values.reminder_lead_days),
        quiet_hours_start: values.quiet_hours_start?.trim() || null,
        quiet_hours_end: values.quiet_hours_end?.trim() || null,
      });
      pushToast({
        title: 'Notification preferences saved',
        description: 'Your reminder delivery settings have been updated.',
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to save preferences',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleSignOut = async () => {
    await logout();
    router.replace('/login');
  };

  const handleRevokeAllSessions = async () => {
    setIsRevokingAll(true);
    try {
      await authApi.logout({ revoke_all: true });
      pushToast({
        title: 'All sessions signed out',
        description: 'All active refresh sessions for your account were revoked.',
        variant: 'info',
      });
      setRevokeAllOpen(false);
      router.replace('/login');
    } catch (err) {
      pushToast({
        title: 'Unable to sign out all sessions',
        description: getErrorMessage(err),
        variant: 'error',
      });
    } finally {
      setIsRevokingAll(false);
    }
  };

  return (
    <div className="mx-auto max-w-4xl space-y-6">
      <div>
        <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
          Account & Preferences
        </p>
        <h1 className="mt-1 font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
          Settings
        </h1>
        <p className="mt-1 text-sm text-text-secondary">
          Manage your personal profile, notification preferences, and active session controls.
        </p>
      </div>

      {/* Personal Profile Settings */}
      <Card>
        <CardHeader>
          <div className="flex items-center gap-2">
            <UserIcon className="h-4 w-4 text-primary" aria-hidden="true" />
            <CardTitle>Personal Profile</CardTitle>
          </div>
          <CardDescription>
            Personal account details apply across all households you belong to.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-5">
          {user ? (
            <div className="grid grid-cols-1 gap-3 rounded-control border border-border bg-background p-4 text-xs sm:grid-cols-3">
              <div>
                <p className="font-medium text-text-secondary">Email</p>
                <p className="mt-0.5 font-medium text-text-primary">{user.email}</p>
              </div>
              <div>
                <p className="font-medium text-text-secondary">Email Verification</p>
                <p className="mt-0.5 inline-flex items-center gap-1 font-medium text-text-primary">
                  <CheckCircle2
                    className={`h-3.5 w-3.5 ${user.email_verified ? 'text-success' : 'text-warning'}`}
                    aria-hidden="true"
                  />
                  <span>{user.email_verified ? 'Verified' : 'Pending verification'}</span>
                </p>
              </div>
              <div>
                <p className="font-medium text-text-secondary">Member Since</p>
                <p className="mt-0.5 font-mono text-text-primary">
                  {formatDateOnly(user.created_at)}
                </p>
              </div>
            </div>
          ) : null}

          <form
            onSubmit={profileForm.handleSubmit(handleSaveProfile)}
            className="space-y-4"
            noValidate
          >
            <FormField
              id="settings-display-name"
              label="Display Name"
              required
              error={profileForm.formState.errors.display_name?.message}
            >
              <Input
                id="settings-display-name"
                placeholder="Your name"
                hasError={Boolean(profileForm.formState.errors.display_name)}
                {...profileForm.register('display_name')}
              />
            </FormField>

            <div className="flex justify-end">
              <Button
                type="submit"
                isLoading={updateProfile.isPending}
                loadingLabel="Saving..."
              >
                Save Profile
              </Button>
            </div>
          </form>
        </CardContent>
      </Card>

      {/* Personal Notification Preferences */}
      <Card id="notification-preferences">
        <CardHeader>
          <div className="flex items-center gap-2">
            <Bell className="h-4 w-4 text-primary" aria-hidden="true" />
            <CardTitle>Notification Preferences</CardTitle>
          </div>
          <CardDescription>
            Choose how and when Freshly delivers personal reminders and household activity alerts.
          </CardDescription>
        </CardHeader>
        <CardContent>
          {prefsQuery.isLoading ? (
            <LoadingSkeleton rows={4} label="Loading notification preferences" />
          ) : prefsQuery.error ? (
            <ErrorState
              title="Unable to load notification preferences"
              message={getErrorMessage(prefsQuery.error)}
              onRetry={() => void prefsQuery.refetch()}
            />
          ) : (
            <form
              onSubmit={prefsForm.handleSubmit(handleSavePreferences)}
              className="space-y-5"
              noValidate
            >
              <div className="space-y-3 rounded-control border border-border bg-background p-4">
                <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
                  Delivery Channels & Categories
                </p>

                <label className="flex cursor-pointer items-start gap-3 text-sm text-text-primary">
                  <input
                    type="checkbox"
                    className="mt-1 h-4 w-4 rounded border-border text-primary"
                    {...prefsForm.register('in_app_enabled')}
                  />
                  <span>
                    <span className="font-medium">In-app notifications</span>
                    <span className="block text-xs text-text-secondary">
                      Show alerts and reminders in your Freshly notifications inbox.
                    </span>
                  </span>
                </label>

                <label className="flex cursor-pointer items-start gap-3 text-sm text-text-primary">
                  <input
                    type="checkbox"
                    className="mt-1 h-4 w-4 rounded border-border text-primary"
                    {...prefsForm.register('push_enabled')}
                  />
                  <span>
                    <span className="font-medium">Mobile push notifications</span>
                    <span className="block text-xs text-text-secondary">
                      Deliver alerts to registered mobile devices when supported.
                    </span>
                  </span>
                </label>

                <label className="flex cursor-pointer items-start gap-3 text-sm text-text-primary">
                  <input
                    type="checkbox"
                    className="mt-1 h-4 w-4 rounded border-border text-primary"
                    {...prefsForm.register('expiry_attention_enabled')}
                  />
                  <span>
                    <span className="font-medium">Expiry attention alerts</span>
                    <span className="block text-xs text-text-secondary">
                      Notify when items enter Consume Soon or Urgent Attention windows.
                    </span>
                  </span>
                </label>

                <label className="flex cursor-pointer items-start gap-3 text-sm text-text-primary">
                  <input
                    type="checkbox"
                    className="mt-1 h-4 w-4 rounded border-border text-primary"
                    {...prefsForm.register('household_activity_enabled')}
                  />
                  <span>
                    <span className="font-medium">Household activity & invitations</span>
                    <span className="block text-xs text-text-secondary">
                      Notify about membership updates and household invitations.
                    </span>
                  </span>
                </label>

                <label className="flex cursor-pointer items-start gap-3 text-sm text-text-primary">
                  <input
                    type="checkbox"
                    className="mt-1 h-4 w-4 rounded border-border text-primary"
                    {...prefsForm.register('scan_completed_enabled')}
                  />
                  <span>
                    <span className="font-medium">AI scan processing updates</span>
                    <span className="block text-xs text-text-secondary">
                      Notify when package scan extraction is ready for your review.
                    </span>
                  </span>
                </label>
              </div>

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
                <FormField
                  id="pref-lead-days"
                  label="Reminder Lead Days"
                  required
                  hint="0 to 30 days before target date."
                  error={prefsForm.formState.errors.reminder_lead_days?.message}
                >
                  <Input
                    id="pref-lead-days"
                    type="number"
                    min={0}
                    max={30}
                    hasError={Boolean(prefsForm.formState.errors.reminder_lead_days)}
                    {...prefsForm.register('reminder_lead_days')}
                  />
                </FormField>

                <FormField
                  id="pref-quiet-start"
                  label="Quiet Hours Start"
                  hint="24-hour HH:MM (e.g., 22:00)."
                  error={prefsForm.formState.errors.quiet_hours_start?.message}
                >
                  <Input
                    id="pref-quiet-start"
                    placeholder="22:00"
                    hasError={Boolean(prefsForm.formState.errors.quiet_hours_start)}
                    {...prefsForm.register('quiet_hours_start')}
                  />
                </FormField>

                <FormField
                  id="pref-quiet-end"
                  label="Quiet Hours End"
                  hint="24-hour HH:MM (e.g., 07:00)."
                  error={prefsForm.formState.errors.quiet_hours_end?.message}
                >
                  <Input
                    id="pref-quiet-end"
                    placeholder="07:00"
                    hasError={Boolean(prefsForm.formState.errors.quiet_hours_end)}
                    {...prefsForm.register('quiet_hours_end')}
                  />
                </FormField>
              </div>

              <div className="flex justify-end">
                <Button
                  type="submit"
                  isLoading={updatePrefs.isPending}
                  loadingLabel="Saving preferences..."
                >
                  Save Notification Preferences
                </Button>
              </div>
            </form>
          )}
        </CardContent>
      </Card>

      {/* Active Household Settings Link (Distinct from Personal Settings) */}
      <Card>
        <CardHeader>
          <div className="flex items-center gap-2">
            <Home className="h-4 w-4 text-primary" aria-hidden="true" />
            <CardTitle>Household Settings</CardTitle>
          </div>
          <CardDescription>
            Household configuration, members, invitations, and storage locations are scoped to each
            household separately from your personal settings.
          </CardDescription>
        </CardHeader>
        <CardContent className="flex flex-wrap items-center justify-between gap-4">
          {activeHousehold ? (
            <>
              <div>
                <p className="text-sm font-semibold text-text-primary">{activeHousehold.name}</p>
                <p className="mt-0.5 text-xs text-text-secondary">
                  Role: <span className="font-mono font-semibold">{activeHousehold.my_role ?? 'MEMBER'}</span>{' '}
                  · Timezone: <span className="font-mono">{activeHousehold.timezone}</span>
                </p>
              </div>
              <div className="flex flex-wrap gap-2">
                <Link
                  href={`/households/${activeHousehold.id}`}
                  className="inline-flex h-9 items-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
                >
                  Manage Active Household
                </Link>
                <Link
                  href="/households"
                  className="inline-flex h-9 items-center rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
                >
                  All Households
                </Link>
              </div>
            </>
          ) : (
            <>
              <p className="text-sm text-text-secondary">
                No active household selected yet. Create or join a household to configure shared
                settings.
              </p>
              <Link
                href="/households"
                className="inline-flex h-9 items-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
              >
                Open Households
              </Link>
            </>
          )}
        </CardContent>
      </Card>

      {/* Session & Security Controls */}
      <Card>
        <CardHeader>
          <div className="flex items-center gap-2">
            <Shield className="h-4 w-4 text-primary" aria-hidden="true" />
            <CardTitle>Session & Security</CardTitle>
          </div>
          <CardDescription>
            Manage your active authentication session or recover your password.
          </CardDescription>
        </CardHeader>
        <CardContent className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap gap-2">
            <Button variant="secondary" onClick={() => void handleSignOut()}>
              <LogOut className="h-4 w-4" aria-hidden="true" />
              <span>Sign Out</span>
            </Button>
            <Button variant="destructive" onClick={() => setRevokeAllOpen(true)}>
              Sign Out All Devices
            </Button>
          </div>

          <Link
            href="/forgot-password"
            className="text-sm font-medium text-primary hover:underline"
          >
            Reset Password
          </Link>
        </CardContent>
      </Card>

      <Modal
        isOpen={revokeAllOpen}
        onClose={() => setRevokeAllOpen(false)}
        title="Sign Out All Devices?"
        description="This revokes all active refresh tokens across every browser and mobile device signed into your account."
      >
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={() => setRevokeAllOpen(false)}>
            Cancel
          </Button>
          <Button
            variant="destructive"
            isLoading={isRevokingAll}
            loadingLabel="Revoking sessions..."
            onClick={() => void handleRevokeAllSessions()}
          >
            Confirm Sign Out All
          </Button>
        </div>
      </Modal>
    </div>
  );
}
