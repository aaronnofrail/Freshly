'use client';

import React, { Suspense } from 'react';
import { useSearchParams } from 'next/navigation';
import { ScanWorkspace } from '@/components/scanner/ScanWorkspace';
import { LoadingSkeleton } from '@/components/ui/StateFeedback';

function ScansPageContent() {
  const searchParams = useSearchParams();
  const sessionId = searchParams.get('session') ?? searchParams.get('sessionId');
  return <ScanWorkspace initialSessionId={sessionId} />;
}

export default function ScansPage() {
  return (
    <Suspense fallback={<LoadingSkeleton rows={4} label="Loading scanner" />}>
      <ScansPageContent />
    </Suspense>
  );
}
