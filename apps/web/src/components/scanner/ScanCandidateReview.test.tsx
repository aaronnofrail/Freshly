import React from 'react';
import { screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { ScanSessionDetail } from '@/lib/api/types';
import { renderWithQueryClient } from '@/test/test-utils';
import { ScanCandidateReview } from './ScanCandidateReview';

vi.mock('next/link', () => ({
  default: ({ href, children, ...props }: React.AnchorHTMLAttributes<HTMLAnchorElement> & { href: string }) => (
    <a href={href} {...props}>
      {children}
    </a>
  ),
}));

vi.mock('@/lib/api/hooks', () => ({
  useFoodCategories: () => ({
    isLoading: false,
    data: {
      data: [
        { id: 'cat-dairy', slug: 'dairy', name: 'Dairy' },
        { id: 'cat-produce', slug: 'produce', name: 'Produce' },
      ],
    },
  }),
  useMeasurementUnits: () => ({
    isLoading: false,
    data: {
      data: [
        { code: 'l', name: 'Liter', dimension: 'VOLUME' },
        { code: 'pcs', name: 'Pieces', dimension: 'COUNT' },
      ],
    },
  }),
  useStorageLocations: () => ({
    isLoading: false,
    data: {
      data: [
        {
          id: 'loc-fridge',
          household_id: 'hh-1',
          name: 'Main Fridge',
          storage_type: 'REFRIGERATOR',
          created_at: '2026-01-01T00:00:00Z',
          updated_at: '2026-01-01T00:00:00Z',
        },
      ],
    },
  }),
}));

function makeSession(overrides: Partial<ScanSessionDetail> = {}): ScanSessionDetail {
  return {
    scan_session_id: 'scan-1',
    household_id: 'hh-1',
    requested_by: 'user-1',
    status: 'REVIEW_REQUIRED',
    created_at: '2026-05-01T00:00:00Z',
    updated_at: '2026-05-01T00:00:00Z',
    candidates: [
      {
        id: 'cand-1',
        suggested_name: 'Greek Yogurt',
        suggested_category_id: 'cat-dairy',
        suggested_quantity: 2,
        suggested_unit: 'pcs',
        suggested_package_date: '2026-05-15',
        suggested_package_date_type: 'BEST_BEFORE',
        confidence: 0.72,
        requires_review: true,
        uncertain_fields: ['package_date'],
        extracted_text: 'GREEK YOGURT\nBB 15 MAY 2026',
      },
    ],
    ...overrides,
  };
}

describe('ScanCandidateReview', () => {
  const onConfirm = vi.fn().mockResolvedValue(undefined);
  const onCancelScan = vi.fn().mockResolvedValue(undefined);

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('shows non-authoritative AI draft warnings, OCR text, uncertain fields, and safety disclaimer', () => {
    renderWithQueryClient(
      <ScanCandidateReview
        session={makeSession()}
        isConfirming={false}
        isCancelling={false}
        onConfirm={onConfirm}
        onCancelScan={onCancelScan}
      />,
    );

    expect(
      screen.getByText(/Review Required — Unconfirmed Scan Candidate/i),
    ).toBeInTheDocument();
    expect(screen.getByText(/Extraction confidence: 72%/i)).toBeInTheDocument();
    expect(
      screen.getByText(/Extraction confidence reflects OCR\/recognition certainty only — never food safety/i),
    ).toBeInTheDocument();
    expect(screen.getByText(/Uncertain fields flagged by recognition:/i)).toBeInTheDocument();
    expect(screen.getByText(/GREEK YOGURT/)).toBeInTheDocument();
    expect(screen.getByText(/not food safety certifications/i)).toBeInTheDocument();
  });

  it('blocks saving until explicit user confirmation checkbox is checked and allows clearing uncertain dates', async () => {
    const user = userEvent.setup();
    renderWithQueryClient(
      <ScanCandidateReview
        session={makeSession()}
        isConfirming={false}
        isCancelling={false}
        onConfirm={onConfirm}
        onCancelScan={onCancelScan}
      />,
    );

    await user.click(screen.getByRole('button', { name: /confirm & add to inventory/i }));
    expect(
      await screen.findByText(/Please confirm that you have reviewed the extracted candidate details/i),
    ).toBeInTheDocument();
    expect(onConfirm).not.toHaveBeenCalled();

    // Clear the uncertain extracted date and edit name
    await user.click(screen.getByRole('button', { name: /clear extracted date/i }));
    const nameInput = screen.getByLabelText(/Food Name/i);
    await user.clear(nameInput);
    await user.type(nameInput, 'Plain Greek Yogurt');

    await user.click(
      screen.getByRole('checkbox', {
        name: /I have reviewed the candidate values above/i,
      }),
    );
    await user.click(screen.getByRole('button', { name: /confirm & add to inventory/i }));

    await waitFor(() => {
      expect(onConfirm).toHaveBeenCalledTimes(1);
    });
    expect(onConfirm).toHaveBeenCalledWith(
      expect.objectContaining({
        candidate_id: 'cand-1',
        name: 'Plain Greek Yogurt',
        category_id: 'cat-dairy',
        quantity: 2,
        unit: 'pcs',
        package_date: null,
        package_date_type: 'UNKNOWN',
      }),
    );
  });

  it('invokes onCancelScan when Reject & Cancel Scan is clicked', async () => {
    const user = userEvent.setup();
    renderWithQueryClient(
      <ScanCandidateReview
        session={makeSession()}
        isConfirming={false}
        isCancelling={false}
        onConfirm={onConfirm}
        onCancelScan={onCancelScan}
      />,
    );

    await user.click(screen.getByRole('button', { name: /reject & cancel scan/i }));
    expect(onCancelScan).toHaveBeenCalledTimes(1);
  });
});
