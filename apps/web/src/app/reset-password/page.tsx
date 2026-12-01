'use client';

import React, { Suspense, useState } from 'react';
import Link from 'next/link';
import { useSearchParams } from 'next/navigation';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { CheckCircle2, Eye, EyeOff } from 'lucide-react';
import { authApi } from '@/lib/api/endpoints';
import { getErrorMessage } from '@/lib/api/errors';
import { resetPasswordSchema } from '@/lib/validation/schemas';
import { AuthShell } from '@/components/auth/AuthShell';
import { Button } from '@/components/ui/Button';
import { FormField, Input } from '@/components/ui/Field';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface ResetValues {
  token: string;
  new_password: string;
  confirm_password: string;
}

function ResetPasswordContent() {
  const searchParams = useSearchParams();
  const initialToken = searchParams.get('token') ?? '';

  const [showPassword, setShowPassword] = useState(false);
  const [submitError, setSubmitError] = useState('');
  const [successMessage, setSuccessMessage] = useState('');

  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm<ResetValues>({
    resolver: zodResolver(resetPasswordSchema),
    defaultValues: {
      token: initialToken,
      new_password: '',
      confirm_password: '',
    },
  });

  const onSubmit = async (values: ResetValues) => {
    setSubmitError('');
    try {
      const res = await authApi.resetPassword({
        token: values.token.trim(),
        new_password: values.new_password,
      });
      setSuccessMessage(
        res.data?.message || 'Your password has been updated. Please sign in with your new password.',
      );
    } catch (err) {
      setSubmitError(getErrorMessage(err, 'Unable to reset password. Check that your token is valid and unexpired.'));
    }
  };

  return (
    <AuthShell
      title="Set a new password"
      description="Paste your single-use recovery token and choose a new password."
      footer={
        <p>
          <Link href="/login" className="font-semibold text-primary hover:underline">
            Return to sign in
          </Link>
        </p>
      }
    >
      {submitError ? <ErrorState title="Reset failed" message={submitError} /> : null}

      {successMessage ? (
        <div
          role="status"
          className="space-y-4 rounded-card border border-success/40 bg-[#EEF7F2] p-4 text-sm text-[#1D593A]"
        >
          <div className="flex items-start gap-2.5">
            <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-success" aria-hidden="true" />
            <div>
              <p className="font-semibold">Password updated</p>
              <p className="mt-1 text-xs">{successMessage}</p>
            </div>
          </div>
          <Link
            href="/login"
            className="inline-flex h-10 w-full items-center justify-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
          >
            Sign in with new password
          </Link>
        </div>
      ) : (
        <form onSubmit={handleSubmit(onSubmit)} className="space-y-4" noValidate>
          <FormField
            id="reset-token"
            label="Recovery token"
            required
            hint="At least 16 characters from your recovery email."
            error={errors.token?.message}
          >
            <Input
              id="reset-token"
              type="text"
              placeholder="Paste recovery token"
              hasError={Boolean(errors.token)}
              className="font-mono text-xs"
              {...register('token')}
            />
          </FormField>

          <FormField
            id="reset-new-password"
            label="New password"
            required
            hint="Minimum 8 characters."
            error={errors.new_password?.message}
          >
            <div className="relative">
              <Input
                id="reset-new-password"
                type={showPassword ? 'text' : 'password'}
                autoComplete="new-password"
                placeholder="Enter new password"
                hasError={Boolean(errors.new_password)}
                className="pr-10"
                {...register('new_password')}
              />
              <button
                type="button"
                onClick={() => setShowPassword((prev) => !prev)}
                aria-label={showPassword ? 'Hide password' : 'Show password'}
                className="absolute inset-y-0 right-0 flex items-center px-3 text-text-secondary hover:text-text-primary"
              >
                {showPassword ? (
                  <EyeOff className="h-4 w-4" aria-hidden="true" />
                ) : (
                  <Eye className="h-4 w-4" aria-hidden="true" />
                )}
              </button>
            </div>
          </FormField>

          <FormField
            id="reset-confirm-password"
            label="Confirm new password"
            required
            error={errors.confirm_password?.message}
          >
            <Input
              id="reset-confirm-password"
              type={showPassword ? 'text' : 'password'}
              autoComplete="new-password"
              placeholder="Re-enter new password"
              hasError={Boolean(errors.confirm_password)}
              {...register('confirm_password')}
            />
          </FormField>

          <Button
            type="submit"
            className="w-full"
            isLoading={isSubmitting}
            loadingLabel="Updating password..."
          >
            Update password
          </Button>
        </form>
      )}
    </AuthShell>
  );
}

export default function ResetPasswordPage() {
  return (
    <Suspense
      fallback={
        <div className="mx-auto max-w-md px-4 py-12">
          <LoadingSkeleton rows={4} label="Loading reset password form" />
        </div>
      }
    >
      <ResetPasswordContent />
    </Suspense>
  );
}
