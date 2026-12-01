'use client';

import React, { Suspense, useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { useSearchParams } from 'next/navigation';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { CheckCircle2 } from 'lucide-react';
import { authApi } from '@/lib/api/endpoints';
import { getErrorMessage } from '@/lib/api/errors';
import { useAuth } from '@/lib/providers/AppProviders';
import { verifyEmailSchema } from '@/lib/validation/schemas';
import { AuthShell } from '@/components/auth/AuthShell';
import { Button } from '@/components/ui/Button';
import { FormField, Input } from '@/components/ui/Field';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface VerifyValues {
  token: string;
}

function VerifyEmailContent() {
  const searchParams = useSearchParams();
  const initialToken = searchParams.get('token') ?? '';
  const { isAuthenticated, refreshUser } = useAuth();

  const [statusMessage, setStatusMessage] = useState('');
  const [submitError, setSubmitError] = useState('');
  const [autoSubmitting, setAutoSubmitting] = useState(false);
  const autoSubmittedRef = useRef(false);

  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm<VerifyValues>({
    resolver: zodResolver(verifyEmailSchema),
    defaultValues: { token: initialToken },
  });

  const submitToken = React.useCallback(
    async (token: string) => {
      setSubmitError('');
      try {
        const res = await authApi.verifyEmail({ token: token.trim() });
        setStatusMessage(res.data?.message || 'Your email address has been verified.');
        if (isAuthenticated) {
          await refreshUser();
        }
      } catch (err) {
        setSubmitError(
          getErrorMessage(err, 'Verification failed. The token may be invalid or expired.'),
        );
      }
    },
    [isAuthenticated, refreshUser],
  );

  useEffect(() => {
    if (initialToken.trim().length >= 16 && !autoSubmittedRef.current) {
      autoSubmittedRef.current = true;
      setAutoSubmitting(true);
      void submitToken(initialToken).finally(() => setAutoSubmitting(false));
    }
  }, [initialToken, submitToken]);

  return (
    <AuthShell
      title="Verify your email address"
      description="Confirm your email address using the single-use verification token sent to your inbox."
      footer={
        <p>
          <Link
            href={isAuthenticated ? '/dashboard' : '/login'}
            className="font-semibold text-primary hover:underline"
          >
            {isAuthenticated ? 'Go to dashboard' : 'Go to sign in'}
          </Link>
        </p>
      }
    >
      {autoSubmitting ? <LoadingSkeleton rows={2} label="Verifying email token" /> : null}

      {submitError ? <ErrorState title="Verification failed" message={submitError} /> : null}

      {statusMessage ? (
        <div
          role="status"
          className="space-y-4 rounded-card border border-success/40 bg-[#EEF7F2] p-4 text-sm text-[#1D593A]"
        >
          <div className="flex items-start gap-2.5">
            <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-success" aria-hidden="true" />
            <div>
              <p className="font-semibold">Email verified</p>
              <p className="mt-1 text-xs">{statusMessage}</p>
            </div>
          </div>
          <Link
            href={isAuthenticated ? '/dashboard' : '/login'}
            className="inline-flex h-10 w-full items-center justify-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
          >
            {isAuthenticated ? 'Continue to Dashboard' : 'Continue to Sign in'}
          </Link>
        </div>
      ) : (
        <form
          onSubmit={handleSubmit((values) => submitToken(values.token))}
          className="space-y-4"
          noValidate
        >
          <FormField
            id="verify-token"
            label="Verification token"
            required
            error={errors.token?.message}
          >
            <Input
              id="verify-token"
              type="text"
              placeholder="Paste verification token"
              hasError={Boolean(errors.token)}
              className="font-mono text-xs"
              {...register('token')}
            />
          </FormField>

          <Button
            type="submit"
            className="w-full"
            isLoading={isSubmitting || autoSubmitting}
            loadingLabel="Verifying..."
          >
            Verify email
          </Button>
        </form>
      )}
    </AuthShell>
  );
}

export default function VerifyEmailPage() {
  return (
    <Suspense
      fallback={
        <div className="mx-auto max-w-md px-4 py-12">
          <LoadingSkeleton rows={3} label="Loading verification page" />
        </div>
      }
    >
      <VerifyEmailContent />
    </Suspense>
  );
}
