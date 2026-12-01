'use client';

import React, { useState } from 'react';
import Link from 'next/link';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { CheckCircle2 } from 'lucide-react';
import { authApi } from '@/lib/api/endpoints';
import { getErrorMessage } from '@/lib/api/errors';
import { forgotPasswordSchema } from '@/lib/validation/schemas';
import { AuthShell } from '@/components/auth/AuthShell';
import { Button } from '@/components/ui/Button';
import { FormField, Input } from '@/components/ui/Field';
import { ErrorState } from '@/components/ui/StateFeedback';

interface ForgotValues {
  email: string;
}

export default function ForgotPasswordPage() {
  const [submittedMessage, setSubmittedMessage] = useState('');
  const [submitError, setSubmitError] = useState('');

  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm<ForgotValues>({
    resolver: zodResolver(forgotPasswordSchema),
    defaultValues: { email: '' },
  });

  const onSubmit = async (values: ForgotValues) => {
    setSubmitError('');
    try {
      const res = await authApi.forgotPassword({ email: values.email.trim() });
      setSubmittedMessage(
        res.data?.message ||
          'If an account exists for that email address, password recovery instructions have been sent.',
      );
    } catch (err) {
      setSubmitError(getErrorMessage(err));
    }
  };

  return (
    <AuthShell
      title="Reset your password"
      description="Enter the email associated with your Freshly account to receive a reset token."
      footer={
        <p>
          Remembered your password?{' '}
          <Link href="/login" className="font-semibold text-primary hover:underline">
            Back to sign in
          </Link>
        </p>
      }
    >
      {submitError ? <ErrorState title="Request failed" message={submitError} /> : null}

      {submittedMessage ? (
        <div
          role="status"
          className="space-y-4 rounded-card border border-success/40 bg-[#EEF7F2] p-4 text-sm text-[#1D593A]"
        >
          <div className="flex items-start gap-2.5">
            <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-success" aria-hidden="true" />
            <div className="space-y-1">
              <p className="font-semibold">Check your inbox</p>
              <p className="text-xs leading-relaxed">{submittedMessage}</p>
            </div>
          </div>
          <div className="flex flex-wrap gap-2">
            <Link
              href="/reset-password"
              className="inline-flex h-9 items-center rounded-control bg-primary px-3.5 text-xs font-semibold text-white hover:bg-[#123d30]"
            >
              Enter reset token
            </Link>
            <Link
              href="/login"
              className="inline-flex h-9 items-center rounded-control border border-border bg-surface px-3.5 text-xs font-medium text-text-primary hover:bg-background"
            >
              Return to sign in
            </Link>
          </div>
        </div>
      ) : (
        <form onSubmit={handleSubmit(onSubmit)} className="space-y-4" noValidate>
          <FormField id="forgot-email" label="Email address" required error={errors.email?.message}>
            <Input
              id="forgot-email"
              type="email"
              autoComplete="email"
              placeholder="you@example.com"
              hasError={Boolean(errors.email)}
              {...register('email')}
            />
          </FormField>

          <Button
            type="submit"
            className="w-full"
            isLoading={isSubmitting}
            loadingLabel="Sending instructions..."
          >
            Send reset instructions
          </Button>
        </form>
      )}
    </AuthShell>
  );
}
