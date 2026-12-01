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
import { loginSchema } from '@/lib/validation/schemas';
import { AuthShell } from '@/components/auth/AuthShell';
import { Button } from '@/components/ui/Button';
import { FormField, Input } from '@/components/ui/Field';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface LoginValues {
  email: string;
  password: string;
}

function getSafeNextPath(nextParam: string | null): string {
  if (nextParam && nextParam.startsWith('/') && !nextParam.startsWith('//')) {
    return nextParam;
  }
  return '/dashboard';
}

function LoginContent() {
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
  } = useForm<LoginValues>({
    resolver: zodResolver(loginSchema),
    defaultValues: { email: '', password: '' },
  });

  const onSubmit = async (values: LoginValues) => {
    setSubmitError('');
    try {
      const res = await authApi.login({
        email: values.email.trim(),
        password: values.password,
      });
      setAuthSession(res.data);
      pushToast({
        title: 'Welcome back',
        description: `Signed in as ${res.data.user.display_name}.`,
        variant: 'success',
      });
      router.replace(nextPath);
    } catch (err) {
      setSubmitError(getErrorMessage(err, 'Invalid email or password.'));
    }
  };

  return (
    <AuthShell
      title="Sign in to Freshly"
      description="Access your household pantry, expiry alerts, and consumption planner."
      footer={
        <p>
          New to Freshly?{' '}
          <Link
            href={
              nextPath !== '/dashboard'
                ? `/register?next=${encodeURIComponent(nextPath)}`
                : '/register'
            }
            className="font-semibold text-primary hover:underline"
          >
            Create an account
          </Link>
        </p>
      }
    >
      {submitError ? <ErrorState title="Sign-in failed" message={submitError} /> : null}

      <form onSubmit={handleSubmit(onSubmit)} className="space-y-4" noValidate>
        <FormField id="login-email" label="Email address" required error={errors.email?.message}>
          <Input
            id="login-email"
            type="email"
            autoComplete="email"
            placeholder="you@example.com"
            hasError={Boolean(errors.email)}
            {...register('email')}
          />
        </FormField>

        <FormField
          id="login-password"
          label="Password"
          required
          error={errors.password?.message}
        >
          <div className="relative">
            <Input
              id="login-password"
              type={showPassword ? 'text' : 'password'}
              autoComplete="current-password"
              placeholder="Enter your password"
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

        <div className="flex items-center justify-end">
          <Link
            href="/forgot-password"
            className="text-xs font-medium text-primary hover:underline"
          >
            Forgot password?
          </Link>
        </div>

        <Button
          type="submit"
          className="w-full"
          isLoading={isSubmitting}
          loadingLabel="Signing in..."
        >
          Sign in
        </Button>
      </form>
    </AuthShell>
  );
}

export default function LoginPage() {
  return (
    <Suspense
      fallback={
        <div className="mx-auto max-w-md px-4 py-12">
          <LoadingSkeleton rows={3} label="Loading sign-in form" />
        </div>
      }
    >
      <LoginContent />
    </Suspense>
  );
}
