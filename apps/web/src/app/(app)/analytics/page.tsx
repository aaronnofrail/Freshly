'use client';

import React, { useState } from 'react';
import Link from 'next/link';
import { BarChart3, Users } from 'lucide-react';
import type { AnalyticsPeriod } from '@/lib/api/types';
import {
  useHouseholdAnalyticsOverview,
  useHouseholdConsumptionAnalytics,
  useHouseholdWasteAnalytics,
  usePersonalAnalyticsOverview,
} from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useHousehold } from '@/lib/providers/AppProviders';
import {
  DataCompletenessBanner,
  KpiCard,
  PriorityDistributionCard,
  TrendSeriesChart,
  UnitTotalsSummary,
  WasteReasonBreakdownCard,
} from '@/components/analytics/AnalyticsCharts';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { FormField, Input, Select } from '@/components/ui/Field';
import { EmptyState, ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

export default function AnalyticsPage() {
  const { activeHousehold, activeHouseholdId } = useHousehold();

  const [period, setPeriod] = useState<AnalyticsPeriod>('30d');
  const [startDate, setStartDate] = useState('');
  const [endDate, setEndDate] = useState('');
  const [consumptionGroupBy, setConsumptionGroupBy] = useState<
    'day' | 'week' | 'category' | 'member'
  >('week');
  const [wasteGroupBy, setWasteGroupBy] = useState<
    'day' | 'week' | 'category' | 'reason' | 'member'
  >('week');

  const customRangeInvalid =
    period === 'custom' && Boolean(startDate && endDate && startDate > endDate);

  const queryParams = {
    period,
    start_date: period === 'custom' ? startDate || undefined : undefined,
    end_date: period === 'custom' ? endDate || undefined : undefined,
  };

  const overviewQuery = useHouseholdAnalyticsOverview(activeHouseholdId, queryParams);
  const consumptionQuery = useHouseholdConsumptionAnalytics(activeHouseholdId, {
    ...queryParams,
    group_by: consumptionGroupBy,
  });
  const wasteQuery = useHouseholdWasteAnalytics(activeHouseholdId, {
    ...queryParams,
    group_by: wasteGroupBy,
  });
  const personalQuery = usePersonalAnalyticsOverview({
    ...queryParams,
    household_id: activeHouseholdId ?? undefined,
  });

  if (!activeHouseholdId || !activeHousehold) {
    return (
      <EmptyState
        title="No active household"
        description="Select or create a household to view consumption and waste analytics."
        action={
          <Link
            href="/households"
            className="inline-flex h-10 items-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
          >
            Open Households
          </Link>
        }
      />
    );
  }

  const overview = overviewQuery.data?.data;
  const consumption = consumptionQuery.data?.data;
  const waste = wasteQuery.data?.data;
  const personal = personalQuery.data?.data;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
            {activeHousehold.name} · {activeHousehold.timezone}
          </p>
          <h1 className="mt-1 font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
            Household Analytics
          </h1>
          <p className="mt-1 text-sm text-text-secondary">
            Honest reporting based strictly on recorded inventory transactions, separated by unit.
          </p>
        </div>
      </div>

      {/* Period & Grouping Controls */}
      <Card>
        <CardContent className="grid grid-cols-1 gap-4 p-4 sm:grid-cols-2 lg:grid-cols-4">
          <FormField id="analytics-period" label="Time Window">
            <Select
              id="analytics-period"
              value={period}
              onChange={(e) => setPeriod(e.target.value as AnalyticsPeriod)}
            >
              <option value="7d">Last 7 days</option>
              <option value="30d">Last 30 days</option>
              <option value="90d">Last 90 days</option>
              <option value="custom">Custom range</option>
            </Select>
          </FormField>

          {period === 'custom' ? (
            <>
              <FormField id="analytics-start" label="Start Date">
                <Input
                  id="analytics-start"
                  type="date"
                  value={startDate}
                  onChange={(e) => setStartDate(e.target.value)}
                />
              </FormField>
              <FormField
                id="analytics-end"
                label="End Date"
                error={customRangeInvalid ? 'End date must be on or after start date.' : undefined}
              >
                <Input
                  id="analytics-end"
                  type="date"
                  value={endDate}
                  hasError={customRangeInvalid}
                  onChange={(e) => setEndDate(e.target.value)}
                />
              </FormField>
            </>
          ) : null}

          <FormField id="analytics-consume-group" label="Consumption Group By">
            <Select
              id="analytics-consume-group"
              value={consumptionGroupBy}
              onChange={(e) =>
                setConsumptionGroupBy(e.target.value as 'day' | 'week' | 'category' | 'member')
              }
            >
              <option value="day">Day</option>
              <option value="week">Week</option>
              <option value="category">Category</option>
              <option value="member">Member</option>
            </Select>
          </FormField>

          <FormField id="analytics-waste-group" label="Waste Group By">
            <Select
              id="analytics-waste-group"
              value={wasteGroupBy}
              onChange={(e) =>
                setWasteGroupBy(
                  e.target.value as 'day' | 'week' | 'category' | 'reason' | 'member',
                )
              }
            >
              <option value="day">Day</option>
              <option value="week">Week</option>
              <option value="category">Category</option>
              <option value="reason">Waste Reason</option>
              <option value="member">Member</option>
            </Select>
          </FormField>
        </CardContent>
      </Card>

      {period === 'custom' && (!startDate || !endDate) ? (
        <EmptyState
          icon={<BarChart3 className="h-9 w-9 text-primary" aria-hidden="true" />}
          title="Select a custom date range"
          description="Choose both a start date and an end date above to load analytics for a custom window."
        />
      ) : customRangeInvalid ? (
        <ErrorState
          title="Invalid date range"
          message="Start date must be earlier than or equal to end date."
        />
      ) : overviewQuery.isLoading ? (
        <LoadingSkeleton rows={5} label="Loading household analytics" />
      ) : overviewQuery.error ? (
        <ErrorState
          title="Unable to load household analytics"
          message={getErrorMessage(overviewQuery.error)}
          onRetry={() => void overviewQuery.refetch()}
        />
      ) : overview ? (
        <div className="space-y-6">
          <DataCompletenessBanner info={overview.data_completeness} />

          <section aria-label="Analytics KPIs" className="grid grid-cols-2 gap-4 lg:grid-cols-4">
            <KpiCard
              label="Active Items"
              value={overview.active_item_count}
              context="Current batches in pantry"
            />
            <KpiCard
              label="Depleted Items"
              value={overview.depleted_item_count}
              context="Completed batches"
            />
            <KpiCard
              label="Urgent Attention"
              value={overview.priority_distribution.urgent_attention}
              context="Active batches needing review"
            />
            <KpiCard
              label="Active Contributors"
              value={overview.member_participation.length}
              context="Members with logged events"
              dateRange={`${overview.start_date} – ${overview.end_date}`}
            />
          </section>

          <PriorityDistributionCard distribution={overview.priority_distribution} />

          <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
            <Card>
              <CardHeader>
                <CardTitle>Recorded Consumption & Waste Totals</CardTitle>
                <CardDescription>
                  Period: <span className="font-mono">{overview.start_date}</span> to{' '}
                  <span className="font-mono">{overview.end_date}</span>. Totals are kept strictly
                  separate by measurement unit.
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-5">
                <UnitTotalsSummary
                  title="Consumed"
                  totals={overview.consumption_totals}
                  emptyMessage="No recorded consumption events in this window."
                />
                <UnitTotalsSummary
                  title="Discarded / Wasted"
                  totals={overview.waste_totals}
                  emptyMessage="No recorded waste events in this window."
                />
              </CardContent>
            </Card>

            <Card>
              <CardHeader>
                <CardTitle className="flex items-center gap-2">
                  <Users className="h-4 w-4 text-primary" aria-hidden="true" />
                  <span>Member Participation</span>
                </CardTitle>
                <CardDescription>
                  Transaction activity recorded by members in {activeHousehold.name}.
                </CardDescription>
              </CardHeader>
              <CardContent>
                {overview.member_participation.length === 0 ? (
                  <p className="text-sm text-text-secondary">
                    No member transactions recorded during this period.
                  </p>
                ) : (
                  <ul className="divide-y divide-border text-sm">
                    {overview.member_participation.map((member) => (
                      <li
                        key={member.user_id}
                        className="flex items-center justify-between py-2.5 first:pt-0 last:pb-0"
                      >
                        <span className="font-medium text-text-primary">{member.display_name}</span>
                        <span className="font-mono text-xs font-semibold text-text-secondary tabular-nums">
                          {member.transaction_count}{' '}
                          {member.transaction_count === 1 ? 'event' : 'events'}
                        </span>
                      </li>
                    ))}
                  </ul>
                )}
              </CardContent>
            </Card>
          </div>

          {consumptionQuery.isLoading ? (
            <LoadingSkeleton rows={3} label="Loading consumption trend" />
          ) : consumptionQuery.error ? (
            <ErrorState
              title="Unable to load consumption trend"
              message={getErrorMessage(consumptionQuery.error)}
              onRetry={() => void consumptionQuery.refetch()}
            />
          ) : consumption ? (
            <TrendSeriesChart
              title="Consumption Trend"
              description={`Grouped by ${consumptionGroupBy}`}
              series={consumption.series}
              dateRange={`${consumption.start_date} – ${consumption.end_date}`}
              barColorClass="bg-success"
            />
          ) : null}

          {wasteQuery.isLoading ? (
            <LoadingSkeleton rows={3} label="Loading waste analytics" />
          ) : wasteQuery.error ? (
            <ErrorState
              title="Unable to load waste analytics"
              message={getErrorMessage(wasteQuery.error)}
              onRetry={() => void wasteQuery.refetch()}
            />
          ) : waste ? (
            <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
              <TrendSeriesChart
                title="Waste Trend"
                description={`Grouped by ${wasteGroupBy}`}
                series={waste.series}
                dateRange={`${waste.start_date} – ${waste.end_date}`}
                barColorClass="bg-error"
              />
              <WasteReasonBreakdownCard byReason={waste.by_reason} />
            </div>
          ) : null}

          {personal ? (
            <Card>
              <CardHeader>
                <CardTitle>Your Personal Activity in This Household</CardTitle>
                <CardDescription>
                  Items you created ({personal.items_created_count}) and quantities you recorded
                  between {personal.start_date} and {personal.end_date}.
                </CardDescription>
              </CardHeader>
              <CardContent className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <UnitTotalsSummary
                  title="Your Recorded Consumption"
                  totals={personal.consumption_totals}
                  emptyMessage="No consumption logged by you in this period."
                />
                <UnitTotalsSummary
                  title="Your Recorded Waste"
                  totals={personal.waste_totals}
                  emptyMessage="No waste logged by you in this period."
                />
              </CardContent>
            </Card>
          ) : null}
        </div>
      ) : null}
    </div>
  );
}
