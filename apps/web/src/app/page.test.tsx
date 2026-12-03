import React from 'react';
import { render, screen, within } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';
import LandingPage from './page';

const { replace } = vi.hoisted(() => ({ replace: vi.fn() }));

vi.mock('next/link', () => ({
  default: ({
    href,
    children,
    ...props
  }: React.AnchorHTMLAttributes<HTMLAnchorElement> & { href: string }) => (
    <a href={href} {...props}>
      {children}
    </a>
  ),
}));

vi.mock('next/navigation', () => ({
  useRouter: () => ({ replace }),
}));

vi.mock('@/lib/providers/AppProviders', () => ({
  useAuth: () => ({ isAuthenticated: false, isLoading: false }),
}));

describe('LandingPage', () => {
  it('links to the demo from the navbar', () => {
    render(<LandingPage />);

    expect(screen.getByRole('link', { name: 'DEMO' })).toHaveAttribute(
      'href',
      '/demo',
    );
  });

  it('shows four how-it-works cards with the fourth linking to the demo', () => {
    render(<LandingPage />);

    const section = screen.getByRole('region', {
      name: /a calmer pantry in four simple steps/i,
    });
    expect(within(section).getAllByRole('listitem')).toHaveLength(4);
    expect(
      within(section).getByRole('link', { name: /try the demo/i }),
    ).toHaveAttribute('href', '/demo');
  });
});
