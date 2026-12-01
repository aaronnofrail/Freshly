'use client';

import React, { Suspense, useEffect, useState } from 'react';
import Link from 'next/link';
import { useRouter, useSearchParams } from 'next/navigation';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { Eye, EyeOff } from 'lucide-react';
import { authApi } from '@/lib/api/endpoints';
import { getErrorMessage } from '@/lib/api/errors';
import { useAuth, useToast } from '@/lib/providers/AppProviders';
import { registerSchema } from '@/lib/validation/schemas';
import { AuthShell } from '@/components/auth/AuthShell';
import { Button } from '@/components/ui/Button';
import { FormField, Input } from '@/components/ui/Field';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface RegisterValues {
  display_name: string;
  email: string;
  password: string;
  confirm_password: string;
}

function getSafeNextPath(nextParam: string | null): string {
  if (nextParam && nextParam.startsWith('/') && !nextParam.startsWith('//')) {
    return nextParam;
  }
  return '/dashboard';
}

function RegisterContent() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const nextPath = getSafeNextPath(searchParams.get('next'));

  const { isAuthenticated, isLoading: authLoading, setAuthSession } = useAuth();
  const { pushToast } = useToast();
  const [showPassword, setShowPassword] = useState(false);
  const [submitError, setSubmitError] = useState('');

  useEffect(() => {
    if (!authLoading && isAuthenticated) {
      router.replace(nextPath);
    }
  }, [authLoading, isAuthenticated, nextPath, router]);

  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm<RegisterValues>({
    resolver: zodResolver(registerSchema),
    defaultValues: {
      display_name: '',
      email: '',
      password: '',
      confirm_password: '',
    },
  });

  const onSubmit = async (values: RegisterValues) => {
    setSubmitError('');
    try {
      const res = await authApi.register({
        display_name: values.display_name.trim(),
        email: values.email.trim(),
        password: values.password,
      });
      setAuthSession(res.data);
      pushToast({
        title: 'Account created',
        description: 'Next, create or join a household to start tracking food.',
        variant: 'success',
      });
      router.replace(nextPath);
    } catch (err) {
      setSubmitError(getErrorMessage(err, 'Unable to create account.'));
    }
  };

  return (
    <AuthShell
      title="Create your Freshly account"
      description="Start tracking pantry items and reducing household food waste."
      footer={
        <p>
          Already have an account?{' '}
          <Link
            href={
              nextPath !== '/dashboard'
                ? `/login?next=${encodeURIComponent(nextPath)}`
                : '/login'
            }
            className="font-semibold text-primary hover:underline"
          >
            Sign in
          </Link>
        </p>
      }
    >
      {submitError ? <ErrorState title="Registration failed" message={submitError} /> : null}

      <form onSubmit={handleSubmit(onSubmit)} className="space-y-4" noValidate>
        <FormField
          id="register-name"
          label="Display name"
          required
          error={errors.display_name?.message}
        >
          <Input
            id="register-name"
            type="text"
            autoComplete="name"
            placeholder="e.g., Maya Lin"
            hasError={Boolean(errors.display_name)}
            {...register('display_name')}
          />
        </FormField>

        <FormField id="register-email" label="Email address" required error={errors.email?.message}>
          <Input
            id="register-email"
            type="email"
            autoComplete="email"
            placeholder="you@example.com"
            hasError={Boolean(errors.email)}
            {...register('email')}
          />
        </FormField>

        <FormField
          id="register-password"
          label="Password"
          required
          hint="Use at least 8 characters."
          error={errors.password?.message}
        >
          <div className="relative">
            <Input
              id="register-password"
              type={showPassword ? 'text' : 'password'}
              autoComplete="new-password"
              placeholder="Minimum 8 characters"
              hasError={Boolean(errors.password)}
              className="pr-10"
              {...register('password')}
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
          id="register-confirm-password"
          label="Confirm password"
          required
          error={errors.confirm_password?.message}
        >
          <Input
            id="register-confirm-password"
            type={showPassword ? 'text' : 'password'}
            autoComplete="new-password"
            placeholder="Re-enter your password"
            hasError={Boolean(errors.confirm_password)}
            {...register('confirm_password')}
          />
        </FormField>

        <Button
          type="submit"
          className="w-full"
          isLoading={isSubmitting}
          loadingLabel="Creating account..."
        >
          Create account
        </Button>
      </form>
    </AuthShell>
  );
}

export default function RegisterPage() {
  return (
    <Suspense
      fallback={
        <div className="mx-auto max-w-md px-4 py-12">
          <LoadingSkeleton rows={4} label="Loading registration form" />
        </div>
      }
    >
      <RegisterContent />
    </Suspense>
  );
}
