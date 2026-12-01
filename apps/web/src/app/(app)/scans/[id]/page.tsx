'use client';

import React from 'react';
import { useParams } from 'next/navigation';
import { ScanWorkspace } from '@/components/scanner/ScanWorkspace';

export default function ScanSessionDetailPage() {
  const params = useParams<{ id: string }>();
  const sessionId = params.id ? decodeURIComponent(params.id) : null;
  return <ScanWorkspace initialSessionId={sessionId} />;
}
