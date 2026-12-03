# Freshly Demo Studio Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a responsive `/demo` page that embeds Freshly's existing interactive Flutter Web preview inside a phone frame.

**Architecture:** Compile the existing Flutter preview to same-origin static assets at `/mobile-preview/`, then load `/mobile-preview/index.html#/dashboard` in an iframe from a Next.js preview-studio page. Bundle the Flutter output into the existing standalone Docker deployment and verify it through CI.

**Tech Stack:** Next.js 15, React 19, Tailwind CSS, Flutter 3.32+, Dart, GoRouter, Docker multi-stage build, GitHub Actions, Vitest, Flutter Test.

**Spec:** `docs/superpowers/specs/2026-12-02-freshly-demo-studio-design.md`

## Global Constraints

- Keep the existing landing page at `/` unchanged.
- Show the actual Flutter Web preview in the phone frame; do not recreate app screens in React.
- Use same-origin assets under `/mobile-preview/` and local fixture data only.
- Do not run the Next.js auth/session bootstrap from the public `/demo` route.
- Keep camera/scanner unavailable in Web and preserve Android production providers.
- Do not copy InfoKos source code, assets, brand, or Android/WebView architecture.
- Preserve all existing uncommitted work; do not stage or commit unrelated or pre-existing changes.

---

## File Map

- `apps/mobile/tool/build_web_preview.sh` — builds Flutter Web assets at the deployment base path.
- `apps/web/package.json` — exposes the preview asset preparation command.
- `.gitignore` — excludes generated Flutter assets from source control.
- `apps/web/src/app/demo/page.tsx` — provides the public route and page metadata.
- `apps/web/src/app/demo/DemoStudio.tsx` — orchestrates preview readiness, responsive layout, controls, and status.
- `apps/web/src/app/demo/DemoNavbar.tsx` — renders the top navigation for the demo route.
- `apps/web/src/app/demo/DemoPhoneFrame.tsx` — renders the phone bezel, status/home indicators, iframe, and loading/unavailable states.
- `apps/web/src/app/demo/DemoStudio.test.tsx` — tests preview readiness, accessible embedding, and outer controls.
- `apps/web/src/lib/providers/AppProviders.tsx` — skips auth/household bootstrap only on `/demo`.
- `apps/web/src/lib/providers/AppProviders.test.tsx` — verifies `/demo` renders without network/session bootstrap.
- `apps/web/eslint.config.mjs` — excludes generated Flutter web files from lint.
- `apps/web/Dockerfile` — builds Flutter assets and includes them in the standalone runtime.
- `.dockerignore` — excludes locally generated Flutter assets from the Docker context.
- `.github/workflows/ci.yml` — verifies Flutter preview and web build in CI.
- `README.md` — documents preparing and running the local web demo.

The public navbar is currently part of the existing landing page. Keep `/` untouched as required by the spec; reproduce its Freshly visual language in the new demo route rather than refactoring the existing file.

## Task 1: Build Flutter Preview at a Same-Origin Base Path

**Files:**
- Create: `apps/mobile/tool/build_web_preview.sh`
- Modify: `apps/web/package.json`
- Modify: `.gitignore`

**Interfaces:**
- Produces Flutter Web static assets at `apps/web/public/mobile-preview/`.
- `pnpm preview:prepare` from `apps/web/` invokes the build script.
- Flutter's hash-based GoRouter URLs keep child navigation inside `/mobile-preview/`.

- [x] **Step 1: Add the preview build script**

Create `apps/mobile/tool/build_web_preview.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p ../web/public
flutter build web \
  --release \
  --base-href /mobile-preview/ \
  --output ../web/public/mobile-preview
```

- [x] **Step 2: Expose the script and ignore generated output**

Add this entry to `apps/web/package.json`:

```json
"preview:prepare": "cd ../mobile && bash tool/build_web_preview.sh"
```

Add this path to the Web section of the root `.gitignore`:

```gitignore
apps/web/public/mobile-preview/
```

- [x] **Step 3: Build the preview and verify its entry point**

Run:

```bash
cd apps/web
pnpm preview:prepare
test -s public/mobile-preview/index.html
test -s public/mobile-preview/flutter_bootstrap.js
grep -F '<base href="/mobile-preview/">' public/mobile-preview/index.html
```

Expected: Flutter writes the entry point and bootstrap script under the ignored `public/mobile-preview/` directory, and the HTML base URL is `/mobile-preview/`.

- [x] **Step 4: Smoke-test app navigation within the preview prefix**

Run the generated app with a local static server or the Next.js dev server. Open the dashboard, switch to Inventory using Flutter's bottom navigation, then return to Dashboard.

Expected: routes remain in the iframe under `/mobile-preview/` (for example, `/mobile-preview/#/inventory`) and do not navigate the parent Next.js page. If the current Flutter configuration uses path URLs, explicitly enable Flutter's SDK hash URL strategy for Web and repeat this check.

## Task 2: Add the Responsive `/demo` Preview Studio

**Files:**
- Create: `apps/web/src/app/demo/page.tsx`
- Create: `apps/web/src/app/demo/DemoStudio.tsx`
- Create: `apps/web/src/app/demo/DemoNavbar.tsx`
- Create: `apps/web/src/app/demo/DemoPhoneFrame.tsx`
- Create: `apps/web/src/app/demo/DemoStudio.test.tsx`
- Modify: `apps/web/src/lib/providers/AppProviders.tsx`
- Modify: `apps/web/src/lib/providers/AppProviders.test.tsx`

**Interfaces:**
- `page.tsx` exports the public route and a page-specific title/description.
- `DemoStudio` owns the iframe readiness state and reset key.
- The iframe URL is `/mobile-preview/index.html#/dashboard`; its title is `Freshly interactive app preview`.
- `AppProviders` skips `AuthAndHouseholdProvider` only when `usePathname()` is `/demo`; all other routes keep their current provider behavior.

- [x] **Step 1: Write a failing test that `/demo` makes no auth request**

Import `usePathname` from `next/navigation` and mock the hook to return `/` by default:

```tsx
vi.mock('next/navigation', () => ({
  usePathname: vi.fn(() => '/'),
}));
```

In the new case, return `/demo`, render `AppProviders` with plain demo content, and assert the stubbed `fetch` is not called:

```tsx
it('does not bootstrap auth or make a network request on the public demo route', async () => {
  vi.mocked(usePathname).mockReturnValue('/demo');
  render(
    <AppProviders>
      <p>Demo content</p>
    </AppProviders>,
  );

  expect(await screen.findByText('Demo content')).toBeInTheDocument();
  expect(fetch).not.toHaveBeenCalled();
});
```

Keep the existing unauthenticated-route test with `usePathname()` returning `/`; it must continue to pass.

- [x] **Step 2: Write tests for a ready preview, missing assets, and reset**

In `DemoStudio.test.tsx`, mock `fetch` and render `DemoStudio`:

```tsx
it('embeds the Flutter preview when its entry point is available', async () => {
  vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true }));
  render(<DemoStudio />);

  const frame = await screen.findByTitle('Freshly interactive app preview');
  expect(frame).toHaveAttribute('src', '/mobile-preview/index.html#/dashboard');
});

it('explains how to prepare the preview when its entry point is missing', async () => {
  vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: false }));
  render(<DemoStudio />);

  expect(await screen.findByRole('alert')).toHaveTextContent('pnpm preview:prepare');
  expect(screen.queryByTitle('Freshly interactive app preview')).not.toBeInTheDocument();
});

it('shows setup guidance when the Flutter bootstrap asset is missing', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn()
      .mockResolvedValueOnce({ ok: true })
      .mockResolvedValueOnce({ ok: false }),
  );
  render(<DemoStudio />);

  expect(await screen.findByRole('alert')).toHaveTextContent('pnpm preview:prepare');
});
```

Add a third test that clicks the labelled `Reset demo` button and verifies the iframe element is remounted, resetting the in-memory Flutter session.

- [x] **Step 3: Run the focused tests and confirm they fail**

Run from `apps/web/`:

```bash
pnpm test -- src/app/demo/DemoStudio.test.tsx src/lib/providers/AppProviders.test.tsx
```

Expected: demo UI tests fail because the route does not exist, and the auth test fails until `/demo` bypasses the bootstrap.

- [x] **Step 4: Implement the provider bypass and page**

In `AppProviders.tsx`, read the current pathname with `usePathname()`. Keep the existing `QueryClientProvider` and `ToastProvider`, but render children without `AuthAndHouseholdProvider` only when the pathname is exactly `/demo`. Do not change auth behavior on `/`, login, or authenticated routes.

Create `page.tsx` as the route entry point and put interactive client behavior in `DemoStudio.tsx`. The studio must:

- Keep a Freshly navbar above the page content, with working links to `/`, `/demo`, `/login`, and `/register`.
- Use a desktop three-column layout: intro and controls, centered phone frame, and local-demo status.
- Collapse the status panel before tablet widths become cramped; on mobile, retain the navbar, show a compact preview toolbar, and prioritize the phone.
- Use an iframe with `title="Freshly interactive app preview"` and `src="/mobile-preview/index.html#/dashboard"`.
- Check both `/mobile-preview/index.html` and `/mobile-preview/flutter_bootstrap.js` with same-origin `HEAD` requests before showing the iframe; show an accessible `role="alert"` with the exact preparation command if either asset is unavailable.
- Provide working `Buka beranda` and `Reset demo` buttons. Reset by changing the iframe key, not by faking Flutter screen interactions.
- Use existing Freshly Tailwind tokens and Lucide icons; ensure controls have visible focus, accessible labels, touch-friendly dimensions, and reduced-motion-safe transitions.
- Label the status as local sample data and avoid claiming API, camera, or scanner support.

- [x] **Step 5: Run focused tests and web static checks**

Run:

```bash
cd apps/web
pnpm test -- src/app/demo/DemoStudio.test.tsx src/lib/providers/AppProviders.test.tsx
pnpm typecheck
pnpm lint
```

Expected: the new UI tests, TypeScript check, and lint pass.

## Task 3: Bundle the Preview in Docker and CI

**Files:**
- Modify: `apps/web/Dockerfile`
- Modify: `.dockerignore`
- Modify: `.github/workflows/ci.yml`
- Modify: `README.md`

**Interfaces:**
- Docker's Flutter builder stage produces the same `/mobile-preview/` artifact as `pnpm preview:prepare`.
- The Node standalone runtime serves generated assets from `/mobile-preview/`.
- CI runs Flutter analysis/tests and prepares the asset before the Next.js build.

- [x] **Step 1: Add a Flutter preview builder stage**

Before the existing Node build stage in `apps/web/Dockerfile`, add a Flutter SDK stage compatible with the project's Flutter 3.32+ floor:

```dockerfile
FROM ghcr.io/cirruslabs/flutter:3.32.0 AS mobile-preview
WORKDIR /workspace/apps/mobile
COPY apps/mobile/ ./
RUN flutter pub get && bash tool/build_web_preview.sh
```

In the existing Node build stage, after copying `apps/web/`, copy the artifact:

```dockerfile
COPY --from=mobile-preview /workspace/apps/web/public/mobile-preview ./public/mobile-preview
```

In the runtime stage, copy the public assets in addition to the standalone output:

```dockerfile
COPY --from=build /app/public ./public
```

- [ ] **Step 2: Run a Docker build to verify asset paths**

Run from the repository root:

```bash
docker build -f apps/web/Dockerfile -t freshly-web-demo .
```

Expected: both Flutter and Next.js build stages complete without adding Flutter to the Node runtime image.

Local verification was attempted but stopped while Docker downloaded the Flutter 3.32.0 base image (over 1 GB); the image and runtime smoke test remain unverified.

- [x] **Step 3: Extend the web CI job**

Set up Flutter 3.32.0 in the existing web job, then add these checks before the Next.js build:

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
cd ../web
pnpm preview:prepare
```

Keep the existing `pnpm test`, `pnpm typecheck`, `pnpm lint`, and `pnpm build` checks.

- [x] **Step 4: Document local demo preparation**

In the root README's local development section, document:

```bash
cd apps/web
pnpm install --frozen-lockfile
pnpm preview:prepare
pnpm dev
```

Explain that `/demo` uses local sample data, the generated preview is ignored by Git, and camera/scanner functionality is unavailable on Web.

- [ ] **Step 5: Verify the production image serves the preview**

Run the image on port 3000 and check:

```bash
docker run --rm -d --name freshly-web-demo-check -p 3000:3000 freshly-web-demo
curl -fsS http://localhost:3000/mobile-preview/index.html | grep -F 'Freshly Web Preview'
curl -fsS http://localhost:3000/mobile-preview/flutter_bootstrap.js >/dev/null
curl -fsS http://localhost:3000/demo >/dev/null
docker stop freshly-web-demo-check
```

Expected: the Flutter entry point, bootstrap asset, and Next.js demo route all return successfully from the same origin. Stop the named container after verification.

## Final Responsive Smoke Test

- [x] Open `/demo` and verify the Dashboard and Inventory tabs work inside the phone without changing the parent route.
- [x] Verify `Buka beranda` returns the frame to Dashboard and `Reset demo` restores fixture state.
- [x] Check 320px, 375px, 768px, 1024px, and 1440px widths. Confirm no horizontal scrolling, navbar visibility, readable status copy, and a centered phone frame.
- [x] Confirm missing preview assets display the setup alert rather than a blank iframe.
- [x] Run `git status --short` and verify existing worktree changes remain present and un-staged.

## Self-Review

- **Spec coverage:** route/navbar/layout are Task 2; Flutter iframe, local fixtures, reset, and route prefix are Tasks 1–2; auth isolation is Task 2; Docker/CI/local docs and artifact serving are Task 3; accessibility, failure guidance, responsive checks, and Android isolation are covered in Tasks 2–3 and the final smoke test.
- **Placeholder scan:** the plan defines paths, scripts, expected test outcomes, and Docker checks; no TODO/TBD placeholders remain.
- **Type consistency:** `DemoStudio` is the client component exported from its file and imported by `page.tsx`; `DemoPhoneFrame` accepts a nullable iframe ref, preview status, and reset key; iframe title/source, reset behavior, and test selectors use the same literals throughout.

## Worktree Safety

The relevant Flutter preview and landing-page files already contain uncommitted work. Implement against that current state, preserve those changes, and do not stage or commit files during this plan unless the user explicitly asks for commits.
