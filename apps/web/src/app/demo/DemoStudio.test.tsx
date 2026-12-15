import React from 'react';
import { render, screen } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { DemoStudio } from './DemoStudio';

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

describe('DemoStudio', () => {
  let fetchMock: ReturnType<typeof vi.fn>;

  beforeEach(() => {
    fetchMock = vi.fn().mockResolvedValue({ ok: true });
    vi.stubGlobal('fetch', fetchMock);
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('embeds the Flutter preview when its entry point is available', async () => {
    render(<DemoStudio />);

    const frame = await screen.findByTitle('Freshly interactive app preview');
    expect(frame).toHaveAttribute('src', '/mobile-preview/index.html');
    expect(fetchMock).toHaveBeenNthCalledWith(
      1,
      '/mobile-preview/index.html',
      {
        method: 'HEAD',
        cache: 'no-store',
      },
    );
    expect(fetchMock).toHaveBeenNthCalledWith(
      2,
      '/mobile-preview/flutter_bootstrap.js',
      {
        method: 'HEAD',
        cache: 'no-store',
      },
    );
  });

  it('keeps the phone frame at the app viewport size', async () => {
    render(<DemoStudio />);

    await screen.findByTitle('Freshly interactive app preview');

    expect(
      screen.getByRole('region', { name: 'Freshly mobile app preview' }),
    ).toHaveClass('demo-card-pop', 'demo-card-pop--delayed');
    expect(screen.getByTestId('demo-phone-frame')).toHaveClass(
      'h-[730px]',
      'w-[414px]',
      'shrink-0',
    );
    expect(
      screen.getByRole('region', {
        name: 'Phone preview; scroll horizontally on narrow screens',
      }),
    ).toHaveClass(
      'overflow-x-auto',
      'overscroll-x-contain',
      'min-[440px]:overflow-x-visible',
    );
  });

  it('shows setup guidance when the preview entry point is missing', async () => {
    fetchMock
      .mockResolvedValueOnce({ ok: false })
      .mockResolvedValueOnce({ ok: true });
    render(<DemoStudio />);

    const alert = await screen.findByRole('alert');
    expect(alert).toHaveTextContent('Preview is not ready');
    expect(alert).toHaveTextContent('Build the web app before starting the demo.');
    expect(alert).toHaveTextContent('pnpm preview:prepare');
    expect(
      screen.queryByTitle('Freshly interactive app preview'),
    ).not.toBeInTheDocument();
  });

  it('shows setup guidance when the Flutter bootstrap asset is missing', async () => {
    fetchMock
      .mockResolvedValueOnce({ ok: true })
      .mockResolvedValueOnce({ ok: false });
    render(<DemoStudio />);

    expect(await screen.findByRole('alert')).toHaveTextContent(
      'pnpm preview:prepare',
    );
  });
});
