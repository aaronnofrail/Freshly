'use client';

import React, { useState } from 'react';
import Link from 'next/link';
import { Bell, CheckCheck, CheckCircle2, ExternalLink, Info, Settings } from 'lucide-react';
import type { Notification, NotificationType } from '@/lib/api/types';
import {
  useMarkAllNotificationsRead,
  useMarkNotificationRead,
  useNotificationsList,
} from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useHousehold, useToast } from '@/lib/providers/AppProviders';
import { NOTIFICATION_TYPE_LABELS, formatDateTime } from '@/lib/utils/format';
import { Button } from '@/components/ui/Button';
import { Card, CardContent } from '@/components/ui/Card';
import { Select } from '@/components/ui/Field';
import { EmptyState, ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

const NOTIFICATION_TYPES: NotificationType[] = [
  'INVENTORY_ATTENTION',
  'EXPIRY_PRIORITY_CHANGED',
  'HOUSEHOLD_INVITATION',
  'SCAN_COMPLETED',
  'HOUSEHOLD_ACTIVITY',
  'ACCOUNT',
  'SYSTEM',
];

function getReferenceHref(notification: Notification): { href: string; label: string } | null {
  if (!notification.reference_id || !notification.reference_type) {
    return null;
  }
  const refType = notification.reference_type.toLowerCase();
  if (refType === 'inventory_item' || refType === 'inventory') {
    return { href: `/inventory/${notification.reference_id}`, label: 'Open item' };
  }
  if (refType === 'scan_session' || refType === 'scan') {
    return { href: `/scans/${notification.reference_id}`, label: 'Open scan' };
  }
  if (refType === 'household') {
    return { href: `/households/${notification.reference_id}`, label: 'Open household' };
  }
  if (refType === 'household_invitation' || refType === 'invitation') {
    return { href: '/households', label: 'View households' };
  }
  return null;
}

export default function NotificationsPage() {
  const { activeHousehold, activeHouseholdId } = useHousehold();
  const { pushToast } = useToast();

  const [page, setPage] = useState(1);
  const [unreadOnly, setUnreadOnly] = useState(false);
  const [activeHouseholdOnly, setActiveHouseholdOnly] = useState(false);
  const [typeFilter, setTypeFilter] = useState<NotificationType | ''>('');

  const listQuery = useNotificationsList({
    page,
    limit: 20,
    unread_only: unreadOnly || undefined,
    household_id: activeHouseholdOnly && activeHouseholdId ? activeHouseholdId : undefined,
    notification_type: typeFilter || undefined,
  });

  const markRead = useMarkNotificationRead();
  const markAllRead = useMarkAllNotificationsRead();

  const notifications = listQuery.data?.data ?? [];
  const pagination = listQuery.data?.meta?.pagination;
  const hasUnreadInView = notifications.some((n) => !n.read_at);

  const handleMarkRead = async (notification: Notification) => {
    try {
      await markRead.mutateAsync(notification.id);
      pushToast({
        title: 'Notification marked as read',
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to mark notification as read',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleMarkAllRead = async () => {
    try {
      const scopedHouseholdId =
        activeHouseholdOnly && activeHouseholdId ? activeHouseholdId : undefined;
      const result = await markAllRead.mutateAsync(scopedHouseholdId);
      const count = result.data?.updated_count ?? 0;
      pushToast({
        title: 'All notifications marked as read',
        description:
          count > 0
            ? `Marked ${count} notification${count === 1 ? '' : 's'} as read.`
            : 'No unread notifications remained.',
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to mark all as read',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
            {activeHousehold ? activeHousehold.name : 'Account Inbox'}
          </p>
          <h1 className="mt-1 font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
            Notifications
          </h1>
          <p className="mt-1 text-sm text-text-secondary">
            Stay up to date on expiry priority changes, household invitations, and scan activity.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <Button
            variant="secondary"
            onClick={() => void handleMarkAllRead()}
            isLoading={markAllRead.isPending}
            loadingLabel="Marking..."
            disabled={listQuery.isLoading || (!hasUnreadInView && !unreadOnly)}
          >
            <CheckCheck className="h-4 w-4 text-primary" aria-hidden="true" />
            <span>Mark All Read</span>
          </Button>
          <Link
            href="/settings#notification-preferences"
            className="inline-flex h-10 items-center gap-2 rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
          >
            <Settings className="h-4 w-4 text-text-secondary" aria-hidden="true" />
            <span>Preferences</span>
          </Link>
        </div>
      </div>

      {/* Filters */}
      <Card>
        <CardContent className="flex flex-wrap items-center justify-between gap-3 p-4">
          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => {
                setUnreadOnly(false);
                setPage(1);
              }}
              aria-pressed={!unreadOnly}
              className={`rounded-control-sm px-3 py-1.5 text-xs font-semibold transition-colors ${
                !unreadOnly
                  ? 'bg-primary text-white'
                  : 'border border-border bg-surface text-text-primary hover:bg-background'
              }`}
            >
              All
            </button>
            <button
              type="button"
              onClick={() => {
                setUnreadOnly(true);
                setPage(1);
              }}
              aria-pressed={unreadOnly}
              className={`rounded-control-sm px-3 py-1.5 text-xs font-semibold transition-colors ${
                unreadOnly
                  ? 'bg-primary text-white'
                  : 'border border-border bg-surface text-text-primary hover:bg-background'
              }`}
            >
              Unread Only
            </button>

            {activeHousehold ? (
              <label className="ml-2 inline-flex cursor-pointer items-center gap-2 text-xs font-medium text-text-secondary">
                <input
                  type="checkbox"
                  checked={activeHouseholdOnly}
                  onChange={(e) => {
                    setActiveHouseholdOnly(e.target.checked);
                    setPage(1);
                  }}
                  className="h-4 w-4 rounded border-border text-primary"
                />
                <span>Only {activeHousehold.name}</span>
              </label>
            ) : null}
          </div>

          <div className="w-full sm:w-56">
            <Select
              aria-label="Filter by notification type"
              value={typeFilter}
              onChange={(e) => {
                setTypeFilter(e.target.value as NotificationType | '');
                setPage(1);
              }}
              className="py-1.5 text-xs"
            >
              <option value="">All notification types</option>
              {NOTIFICATION_TYPES.map((t) => (
                <option key={t} value={t}>
                  {NOTIFICATION_TYPE_LABELS[t]}
                </option>
              ))}
            </Select>
          </div>
        </CardContent>
      </Card>

      {/* Notification List States */}
      {listQuery.isLoading ? (
        <LoadingSkeleton rows={4} label="Loading notifications" />
      ) : listQuery.error ? (
        <ErrorState
          title="Unable to load notifications"
          message={getErrorMessage(listQuery.error)}
          onRetry={() => void listQuery.refetch()}
        />
      ) : notifications.length === 0 ? (
        <EmptyState
          icon={<Bell className="h-8 w-8" aria-hidden="true" />}
          title={unreadOnly ? 'No unread notifications' : 'No notifications yet'}
          description={
            unreadOnly
              ? 'You have caught up on all unread alerts and reminders.'
              : 'Expiry reminders, scan updates, and household invitations will appear here.'
          }
          action={
            unreadOnly ? (
              <Button variant="secondary" onClick={() => setUnreadOnly(false)}>
                Show All Notifications
              </Button>
            ) : undefined
          }
        />
      ) : (
        <div className="space-y-3">
          <ul className="space-y-3">
            {notifications.map((notification) => {
              const isUnread = !notification.read_at;
              const refLink = getReferenceHref(notification);

              return (
                <li
                  key={notification.id}
                  className={`rounded-card border p-4 shadow-card transition-colors ${
                    isUnread
                      ? 'border-primary/40 bg-[#F4F8F5]'
                      : 'border-border bg-surface'
                  }`}
                >
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div className="min-w-0 flex-1 space-y-1.5">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="rounded-control-sm border border-border bg-background px-2 py-0.5 text-[11px] font-semibold text-text-secondary">
                          {NOTIFICATION_TYPE_LABELS[notification.notification_type] ??
                            notification.notification_type}
                        </span>
                        {isUnread ? (
                          <span className="rounded-control-sm border border-warning/40 bg-[#FEF7EC] px-2 py-0.5 text-[11px] font-semibold text-[#8F550C]">
                            Unread
                          </span>
                        ) : (
                          <span className="text-[11px] font-medium text-text-secondary">
                            Read
                          </span>
                        )}
                        <span className="font-mono text-[11px] text-text-secondary">
                          {formatDateTime(notification.created_at)}
                        </span>
                      </div>

                      <h2 className="font-display text-base font-semibold text-text-primary">
                        {notification.title}
                      </h2>
                      <p className="text-sm text-text-secondary">{notification.message}</p>
                    </div>

                    <div className="flex flex-wrap items-center gap-2">
                      {refLink ? (
                        <Link
                          href={refLink.href}
                          className="inline-flex h-8 items-center gap-1.5 rounded-control-sm border border-border bg-surface px-3 text-xs font-medium text-text-primary hover:bg-background"
                        >
                          <span>{refLink.label}</span>
                          <ExternalLink className="h-3 w-3" aria-hidden="true" />
                        </Link>
                      ) : null}

                      {isUnread ? (
                        <Button
                          variant="secondary"
                          size="sm"
                          onClick={() => void handleMarkRead(notification)}
                          isLoading={markRead.isPending}
                        >
                          <CheckCircle2 className="h-3.5 w-3.5 text-primary" aria-hidden="true" />
                          <span>Mark as read</span>
                        </Button>
                      ) : null}
                    </div>
                  </div>
                </li>
              );
            })}
          </ul>

          {pagination && pagination.total_pages > 1 ? (
            <div className="flex items-center justify-between rounded-card border border-border bg-surface px-4 py-3 text-xs">
              <span className="text-text-secondary">
                Page <span className="font-mono font-semibold">{pagination.page}</span> of{' '}
                <span className="font-mono font-semibold">{pagination.total_pages}</span> (
                {pagination.total_items} total)
              </span>
              <div className="flex gap-2">
                <Button
                  variant="secondary"
                  size="sm"
                  disabled={!pagination.has_prev}
                  onClick={() => setPage((p) => Math.max(1, p - 1))}
                >
                  Previous
                </Button>
                <Button
                  variant="secondary"
                  size="sm"
                  disabled={!pagination.has_next}
                  onClick={() => setPage((p) => p + 1)}
                >
                  Next
                </Button>
              </div>
            </div>
          ) : null}
        </div>
      )}

      <div className="flex items-start gap-2.5 rounded-control border border-info/30 bg-[#EFF5F9] px-4 py-3 text-xs text-[#2B4960]">
        <Info className="mt-0.5 h-4 w-4 shrink-0 text-info" aria-hidden="true" />
        <p>
          <strong>Reminder notice:</strong> Notifications are prompts to help you inspect and
          prioritize food items — they are not food safety verdicts or certifications.
        </p>
      </div>
    </div>
  );
}
