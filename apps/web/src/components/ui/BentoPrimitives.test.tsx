import React from 'react';
import { render, screen } from '@testing-library/react';
import { describe, expect, it } from 'vitest';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from './Card';
import { Button } from './Button';
import { BentoEyebrow, BentoInset, BentoMetric, DotMeter } from './BentoStat';

describe('Botanical Bento UI primitives', () => {
  it('renders Card variants solid, glass, highlight, and ink with expected data-variant attributes', () => {
    const { rerender } = render(
      <Card data-testid="bento-card">
        <CardHeader data-testid="bento-header">
          <CardTitle>Default Solid</CardTitle>
          <CardDescription>Solid description</CardDescription>
        </CardHeader>
        <CardContent>Body</CardContent>
      </Card>,
    );
    expect(screen.getByTestId('bento-card')).toHaveAttribute('data-variant', 'solid');
    expect(screen.getByTestId('bento-card').className).toContain('rounded-card');

    rerender(
      <Card variant="glass" radius="hero" data-testid="bento-card">
        <CardHeader data-testid="bento-header">
          <CardTitle>Frosted</CardTitle>
          <CardDescription>Glass description</CardDescription>
        </CardHeader>
        <CardContent>Body</CardContent>
      </Card>,
    );
    expect(screen.getByTestId('bento-card')).toHaveAttribute('data-variant', 'glass');
    expect(screen.getByTestId('bento-card').className).toContain('rounded-hero');

    rerender(
      <Card variant="highlight" data-testid="bento-card">
        <CardHeader data-testid="bento-header">
          <CardTitle>Amber Title</CardTitle>
          <CardDescription>Highlight description</CardDescription>
        </CardHeader>
        <CardContent>Amber body</CardContent>
      </Card>,
    );
    expect(screen.getByTestId('bento-card')).toHaveAttribute('data-variant', 'highlight');
    expect(screen.getByTestId('bento-header').className).toContain('border-ink/15');
    expect(screen.getByText('Amber Title').className).toContain('text-ink');

    rerender(
      <Card variant="ink" radius="inset" data-testid="bento-card">
        <CardHeader data-testid="bento-header">
          <CardTitle>Ink Title</CardTitle>
          <CardDescription>Ink description</CardDescription>
        </CardHeader>
        <CardContent>Ink body</CardContent>
      </Card>,
    );
    expect(screen.getByTestId('bento-card')).toHaveAttribute('data-variant', 'ink');
    expect(screen.getByTestId('bento-card').className).toContain('rounded-inset');
    expect(screen.getByTestId('bento-header').className).toContain('border-white/15');
    expect(screen.getByText('Ink Title').className).toContain('text-white');
    expect(screen.getByText('Ink description').className).toContain('text-[#C7D3CA]');
  });

  it('renders pill Button with highlight/ink variants and circular trailing arrow badge', () => {
    const { rerender } = render(
      <Button variant="highlight" trailingArrow>
        Get Started
      </Button>,
    );
    const highlightBtn = screen.getByRole('button', { name: 'Get Started' });
    expect(highlightBtn.className).toContain('rounded-full');
    expect(highlightBtn.className).toContain('bg-accent');
    expect(highlightBtn.querySelector('[data-trailing-arrow="true"]')).not.toBeNull();

    rerender(
      <Button variant="ink" trailingArrow>
        Explore Pantry
      </Button>,
    );
    const inkBtn = screen.getByRole('button', { name: 'Explore Pantry' });
    expect(inkBtn.className).toContain('rounded-full');
    expect(inkBtn.className).toContain('bg-ink');
    expect(inkBtn.querySelector('[data-trailing-arrow="true"]')).not.toBeNull();
  });

  it('renders BentoEyebrow, tabular BentoMetric, BentoInset, and DotMeter counts accurately', () => {
    render(
      <div>
        <BentoEyebrow>Expiry Signals</BentoEyebrow>
        <BentoMetric>5</BentoMetric>
        <BentoInset data-testid="bento-inset">
          <span>Nested summary</span>
        </BentoInset>
        <DotMeter total={5} active={3} label="3 of 5 signals active" />
      </div>,
    );
    expect(screen.getByText('Expiry Signals').className).toContain('uppercase');
    expect(screen.getByText('5').className).toContain('tabular-nums');
    expect(screen.getByTestId('bento-inset').className).toContain('rounded-inset');
    const meter = screen.getByLabelText('3 of 5 signals active');
    expect(meter).toBeInTheDocument();
    expect(meter.querySelectorAll('[data-dot="active"]')).toHaveLength(3);
    expect(meter.querySelectorAll('[data-dot="inactive"]')).toHaveLength(2);
  });
});
