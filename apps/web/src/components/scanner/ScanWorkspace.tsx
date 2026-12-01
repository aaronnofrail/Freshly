'use client';

import React, { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { Camera, FileUp, Loader2, RefreshCw, Sparkles, VideoOff } from 'lucide-react';
import type { ConfirmScanRequest } from '@/lib/api/types';
import { scannerApi } from '@/lib/api/endpoints';
import {
  useCancelScanSession,
  useConfirmScanSession,
  useScanSession,
} from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useHousehold, useToast } from '@/lib/providers/AppProviders';
import { ScanCandidateReview } from '@/components/scanner/ScanCandidateReview';
import { Button } from '@/components/ui/Button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import {
  EmptyState,
  ErrorState,
  FoodSafetyDisclaimer,
  LoadingSkeleton,
} from '@/components/ui/StateFeedback';

const ALLOWED_MIME_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp']);
const MAX_FILE_BYTES = 10 * 1024 * 1024;

export function ScanWorkspace({ initialSessionId = null }: { initialSessionId?: string | null }) {
  const router = useRouter();
  const { activeHousehold, activeHouseholdId } = useHousehold();
  const { pushToast } = useToast();

  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [fileError, setFileError] = useState('');
  const [uploadError, setUploadError] = useState('');
  const [isStartingScan, setIsStartingScan] = useState(false);
  const [sessionId, setSessionId] = useState<string | null>(initialSessionId);

  useEffect(() => {
    setSessionId(initialSessionId);
  }, [initialSessionId]);

  // Optional live camera state
  const [cameraActive, setCameraActive] = useState(false);
  const [cameraError, setCameraError] = useState('');
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  const sessionQuery = useScanSession(sessionId);
  const confirmScan = useConfirmScanSession(sessionId ?? '');
  const cancelScan = useCancelScanSession(sessionId ?? '');

  useEffect(() => {
    if (!selectedFile) {
      setPreviewUrl(null);
      return;
    }
    const url = URL.createObjectURL(selectedFile);
    setPreviewUrl(url);
    return () => URL.revokeObjectURL(url);
  }, [selectedFile]);

  const stopCamera = React.useCallback(() => {
    if (streamRef.current) {
      for (const track of streamRef.current.getTracks()) {
        track.stop();
      }
      streamRef.current = null;
    }
    setCameraActive(false);
  }, []);

  useEffect(() => {
    return () => stopCamera();
  }, [stopCamera]);

  const startCamera = async () => {
    setCameraError('');
    if (typeof navigator === 'undefined' || !navigator.mediaDevices?.getUserMedia) {
      setCameraError(
        'Camera capture is unavailable in this browser. Upload an image file or use manual entry instead.',
      );
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment' },
        audio: false,
      });
      streamRef.current = stream;
      setCameraActive(true);
      requestAnimationFrame(() => {
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
        }
      });
    } catch {
      setCameraError(
        'Camera permission was denied or no camera was detected. You can still upload a photo or add food manually.',
      );
    }
  };

  const captureFromCamera = () => {
    const video = videoRef.current;
    if (!video) return;
    const canvas = document.createElement('canvas');
    canvas.width = video.videoWidth || 1280;
    canvas.height = video.videoHeight || 720;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
    canvas.toBlob(
      (blob) => {
        if (!blob) return;
        const captured = new File([blob], `scan-${Date.now()}.jpg`, { type: 'image/jpeg' });
        setSelectedFile(captured);
        setFileError('');
        setUploadError('');
        stopCamera();
      },
      'image/jpeg',
      0.9,
    );
  };

  const handleFileSelected = (file: File | undefined | null) => {
    setFileError('');
    setUploadError('');
    if (!file) return;
    if (!ALLOWED_MIME_TYPES.has(file.type)) {
      setFileError('Unsupported image format. Please choose a JPEG, PNG, or WebP file.');
      return;
    }
    if (file.size > MAX_FILE_BYTES) {
      setFileError('Image is larger than 10 MB. Please choose a smaller photo.');
      return;
    }
    stopCamera();
    setSelectedFile(file);
  };

  const handleStartScan = async () => {
    if (!activeHouseholdId || !selectedFile) return;
    setUploadError('');
    setIsStartingScan(true);
    try {
      const contentType = selectedFile.type as 'image/jpeg' | 'image/png' | 'image/webp';
      const created = await scannerApi.createSession(activeHouseholdId, {
        content_type: contentType,
        file_size_bytes: selectedFile.size,
        filename: selectedFile.name,
      });
      const newSessionId = created.data.scan_session_id;
      await scannerApi.uploadImage(newSessionId, selectedFile);
      await scannerApi.analyze(newSessionId);
      setSessionId(newSessionId);
      pushToast({
        title: 'Image submitted for analysis',
        description: 'Extracting candidate details. You will review everything before saving.',
        variant: 'info',
      });
    } catch (err) {
      setUploadError(
        getErrorMessage(err, 'Unable to upload or analyze the image. You can retry or enter details manually.'),
      );
    } finally {
      setIsStartingScan(false);
    }
  };

  const handleResetScan = () => {
    setSessionId(null);
    setSelectedFile(null);
    setFileError('');
    setUploadError('');
  };

  const handleConfirmCandidate = async (payload: ConfirmScanRequest) => {
    try {
      const result = await confirmScan.mutateAsync(payload);
      pushToast({
        title: 'Item added from scan',
        description: `Confirmed and saved "${result.data.inventory_item.name}" to inventory.`,
        variant: 'success',
      });
      router.push(`/inventory/${result.data.inventory_item.id}`);
    } catch (err) {
      pushToast({
        title: 'Unable to confirm scan item',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleCancelScanSession = async () => {
    if (!sessionId) {
      handleResetScan();
      return;
    }
    try {
      await cancelScan.mutateAsync();
      pushToast({
        title: 'Scan cancelled',
        description: 'Draft scan candidates were discarded without changing inventory.',
        variant: 'info',
      });
      handleResetScan();
    } catch (err) {
      pushToast({
        title: 'Could not cancel scan',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  if (!activeHouseholdId || !activeHousehold) {
    return (
      <EmptyState
        title="No active household"
        description="Select or create a household before scanning food packages."
        action={
          <Link
            href="/households"
            className="inline-flex h-10 items-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
          >
            Open Households
          </Link>
        }
      />
    );
  }

  const session = sessionQuery.data?.data;
  const isProcessing =
    session?.status === 'QUEUED' || session?.status === 'PROCESSING';
  const isReviewReady =
    session?.status === 'REVIEW_REQUIRED' || session?.status === 'COMPLETED';
  const isTerminalFailure =
    session?.status === 'FAILED' ||
    session?.status === 'EXPIRED' ||
    session?.status === 'CANCELLED' ||
    session?.status === 'REJECTED';

  return (
    <div className="mx-auto max-w-4xl space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
            {activeHousehold.name}
          </p>
          <h1 className="mt-1 font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
            Scan Food Package
          </h1>
          <p className="mt-1 text-sm text-text-secondary">
            Capture or upload a package photo to extract draft food details. Nothing is saved
            without your explicit confirmation.
          </p>
        </div>

        <Link
          href="/inventory/new"
          className="inline-flex h-10 items-center rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
        >
          Switch to Manual Entry
        </Link>
      </div>

      {/* Active Session: Polling / Review / Failure */}
      {sessionId ? (
        sessionQuery.isLoading ? (
          <LoadingSkeleton rows={4} label="Loading scan session" />
        ) : sessionQuery.error ? (
          <ErrorState
            title="Unable to load scan session"
            message={getErrorMessage(sessionQuery.error)}
            onRetry={() => void sessionQuery.refetch()}
          />
        ) : isProcessing ? (
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <Loader2 className="h-5 w-5 animate-spin text-primary" aria-hidden="true" />
                <span>Analyzing Package Image...</span>
              </CardTitle>
              <CardDescription>
                Status: <span className="font-mono font-semibold">{session?.status}</span>. Running
                OCR text extraction and candidate recognition.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <ol className="grid grid-cols-1 gap-3 text-xs sm:grid-cols-3">
                <li className="rounded-control border border-success/40 bg-[#EEF7F2] p-3 font-medium text-[#1D593A]">
                  1. Image received
                </li>
                <li className="rounded-control border border-primary/40 bg-background p-3 font-medium text-primary">
                  2. Extracting package text & candidate details
                </li>
                <li className="rounded-control border border-border bg-background p-3 text-text-secondary">
                  3. User review & confirmation
                </li>
              </ol>
              <div className="flex justify-end gap-2">
                <Button
                  variant="secondary"
                  isLoading={cancelScan.isPending}
                  onClick={() => void handleCancelScanSession()}
                >
                  Cancel Scan
                </Button>
              </div>
            </CardContent>
          </Card>
        ) : isReviewReady && session ? (
          <div className="space-y-4">
            {previewUrl ? (
              <Card>
                <CardContent className="p-4">
                  <p className="mb-2 text-xs font-semibold uppercase tracking-wider text-text-secondary">
                    Captured Package Image
                  </p>
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={previewUrl}
                    alt="Uploaded food package preview"
                    className="max-h-64 w-full rounded-control object-contain bg-background"
                  />
                </CardContent>
              </Card>
            ) : null}

            <ScanCandidateReview
              session={session}
              isConfirming={confirmScan.isPending}
              isCancelling={cancelScan.isPending}
              onConfirm={handleConfirmCandidate}
              onCancelScan={handleCancelScanSession}
            />
          </div>
        ) : isTerminalFailure ? (
          <Card>
            <CardHeader>
              <CardTitle>Scan could not be completed ({session?.status})</CardTitle>
              <CardDescription>
                {session?.error_code
                  ? `Reason code: ${session.error_code}. `
                  : ''}
                You can try another photo or enter the food item manually.
              </CardDescription>
            </CardHeader>
            <CardContent className="flex flex-wrap gap-3">
              <Button onClick={handleResetScan}>
                <RefreshCw className="h-4 w-4" aria-hidden="true" />
                <span>Try Another Photo</span>
              </Button>
              <Link
                href="/inventory/new"
                className="inline-flex h-10 items-center rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
              >
                Enter Manually
              </Link>
            </CardContent>
          </Card>
        ) : session?.status === 'CONFIRMED' ? (
          <Card>
            <CardHeader>
              <CardTitle>Scan Confirmed</CardTitle>
              <CardDescription>
                This scan session was already confirmed and saved to inventory.
              </CardDescription>
            </CardHeader>
            <CardContent className="flex flex-wrap gap-3">
              {session.confirmed_inventory_item_id ? (
                <Link
                  href={`/inventory/${session.confirmed_inventory_item_id}`}
                  className="inline-flex h-10 items-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
                >
                  Open Inventory Item
                </Link>
              ) : null}
              <Button variant="secondary" onClick={handleResetScan}>
                Start New Scan
              </Button>
            </CardContent>
          </Card>
        ) : null
      ) : (
        /* Capture / Upload Stage */
        <div className="space-y-5">
          <div className="flex items-start gap-2.5 rounded-card border border-info/30 bg-[#EFF5F9] p-4 text-xs text-[#2B4960]">
            <Sparkles className="mt-0.5 h-4 w-4 shrink-0 text-info" aria-hidden="true" />
            <div className="space-y-1">
              <p className="font-semibold">
                Capture guidance & camera permission notice
              </p>
              <p>
                Hold the package label flat in clear lighting so printed dates (&ldquo;Best
                Before&rdquo;, &ldquo;Use By&rdquo;, &ldquo;EXP&rdquo;) are readable. Camera
                access is optional—you can always upload an existing photo or enter items manually.
              </p>
            </div>
          </div>

          {uploadError ? <ErrorState title="Scan upload failed" message={uploadError} /> : null}
          {fileError ? <ErrorState title="Invalid image file" message={fileError} /> : null}
          {cameraError ? (
            <div
              role="status"
              className="flex items-start gap-2.5 rounded-card border border-warning/40 bg-[#FEF7EC] p-4 text-xs text-[#734409]"
            >
              <VideoOff className="mt-0.5 h-4 w-4 shrink-0 text-warning" aria-hidden="true" />
              <p>{cameraError}</p>
            </div>
          ) : null}

          <Card>
            <CardHeader>
              <CardTitle>1. Capture or Upload Package Photo</CardTitle>
              <CardDescription>
                Accepts JPEG, PNG, or WebP images up to 10 MB.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-5">
              <div className="flex flex-wrap gap-3">
                {!cameraActive ? (
                  <Button type="button" variant="secondary" onClick={() => void startCamera()}>
                    <Camera className="h-4 w-4 text-primary" aria-hidden="true" />
                    <span>Use Camera</span>
                  </Button>
                ) : (
                  <>
                    <Button type="button" onClick={captureFromCamera}>
                      <Camera className="h-4 w-4" aria-hidden="true" />
                      <span>Capture Snapshot</span>
                    </Button>
                    <Button type="button" variant="secondary" onClick={stopCamera}>
                      Stop Camera
                    </Button>
                  </>
                )}

                <Button
                  type="button"
                  variant="secondary"
                  onClick={() => fileInputRef.current?.click()}
                >
                  <FileUp className="h-4 w-4 text-primary" aria-hidden="true" />
                  <span>Choose Image File</span>
                </Button>

                <input
                  ref={fileInputRef}
                  type="file"
                  accept="image/jpeg,image/png,image/webp"
                  aria-label="Upload food package image"
                  onChange={(e) => handleFileSelected(e.target.files?.[0])}
                  className="sr-only"
                />
              </div>

              {cameraActive ? (
                <div className="overflow-hidden rounded-control border border-border bg-black">
                  <video
                    ref={videoRef}
                    autoPlay
                    playsInline
                    muted
                    className="max-h-80 w-full object-contain"
                  />
                </div>
              ) : null}

              {previewUrl && selectedFile ? (
                <div className="space-y-3 rounded-control border border-border bg-background p-4">
                  <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                    <span className="font-medium text-text-primary">{selectedFile.name}</span>
                    <span className="font-mono text-text-secondary">
                      {(selectedFile.size / (1024 * 1024)).toFixed(2)} MB
                    </span>
                  </div>
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={previewUrl}
                    alt="Selected package preview"
                    className="max-h-72 w-full rounded-control object-contain bg-surface"
                  />
                  <div className="flex flex-wrap justify-end gap-2 pt-2">
                    <Button
                      type="button"
                      variant="secondary"
                      onClick={() => {
                        setSelectedFile(null);
                        setFileError('');
                      }}
                    >
                      Retake / Clear
                    </Button>
                    <Button
                      type="button"
                      isLoading={isStartingScan}
                      loadingLabel="Uploading & queuing..."
                      onClick={() => void handleStartScan()}
                    >
                      <Sparkles className="h-4 w-4" aria-hidden="true" />
                      <span>Analyze Package</span>
                    </Button>
                  </div>
                </div>
              ) : !cameraActive ? (
                <div className="flex flex-col items-center justify-center rounded-control border border-dashed border-border bg-background/60 px-6 py-10 text-center">
                  <Camera className="h-8 w-8 text-text-secondary" aria-hidden="true" />
                  <p className="mt-2 text-sm font-medium text-text-primary">
                    No photo selected yet
                  </p>
                  <p className="mt-1 text-xs text-text-secondary">
                    Choose an image file or open your camera above to scan a label.
                  </p>
                </div>
              ) : null}
            </CardContent>
          </Card>

          <FoodSafetyDisclaimer compact />
        </div>
      )}
    </div>
  );
}
