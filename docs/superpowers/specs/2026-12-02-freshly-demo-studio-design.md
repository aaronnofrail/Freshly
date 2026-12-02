# Freshly Demo Studio Design

## Goal

Add a public `/demo` page that presents Freshly's existing interactive Flutter
Web preview inside a phone frame, alongside the Freshly web navigation and
preview controls. Keep the existing landing page and Android behavior intact.

## Reference

Use the public InfoKos preview as a layout reference: a preview studio around
the app, with explanatory controls and status outside the phone frame. Do not
copy its code, assets, brand, or Android/WebView architecture. Freshly's own
Flutter Web preview is the app shown inside the frame.

## Scope

- Add a public Next.js route at `/demo`.
- Keep the existing Freshly web navbar visible above the demo.
- Show the existing Flutter dashboard and supported preview routes in a
  phone-shaped frame.
- Present controls and a clear local-demo status outside the frame.
- Serve the Flutter Web build from the same origin as the Next.js app.
- Preserve all current uncommitted changes; do not alter the existing `/` page
  or production Android providers.

## Out of Scope

- Recreating Flutter screens as React components.
- Connecting preview data to the API, accounts, or persistent storage.
- Adding mobile features, translating existing app screens, or claiming
  scanner/camera support on Web.
- Copying any InfoKos source code or assets.

## Page Layout

- **Desktop:** centered three-part composition with a Freshly intro and demo
  controls on the left, the phone frame in the center, and a concise preview
  status panel on the right.
- **Tablet:** keep the phone and intro visible; move or hide the status panel
  before the layout becomes cramped.
- **Mobile:** retain the web navbar at the top, collapse the intro and controls
  into a compact preview toolbar, and let the framed app dominate the viewport.
  The page must remain usable at 320px without horizontal scrolling.
- The phone frame contains only the Flutter app. Its own in-app navigation and
  content remain rendered by Flutter.

## Preview Behavior

- Load the Flutter Web artifact from a same-origin path such as
  `/mobile-preview/`.
- Use the existing Web-only preview providers and local fixtures. Flutter
  navigation within the frame must remain under the preview path; use hash-based
  routing if needed to avoid collisions with Next.js routes.
- The outer controls provide a direct route to the dashboard and a reload to
  reset the in-memory preview. They do not imitate unsupported app actions.
- The status panel identifies the session as a local sample-data preview and
  does not imply backend or camera availability.
- Keep the existing Flutter scanner/settings unavailable states explicit.

## Build and Hosting

- Build Flutter Web with the supported Flutter SDK in a dedicated Docker build
  stage. Copy the generated static assets under the Next.js `public` directory
  and include `public` in the standalone runtime image.
- Keep the production runtime image Node-based; Flutter is needed only during
  the build.
- Extend CI to run existing Flutter analysis/tests and build the preview
  artifact before verifying the web app.
- Document the local preview asset preparation step so `/demo` does not render
  a blank iframe when its Flutter artifact has not been built.
- Keep the existing Docker Compose single-origin deployment.

## Accessibility and Failure States

- Give the iframe a descriptive title and demo controls visible focus states
  and accessible names.
- Keep controls keyboard-operable and large enough for touch.
- Respect reduced motion and avoid hover-only actions.
- If the preview artifact is missing or fails to load, show a clear message
  with the command needed to prepare it; do not present a blank phone as a
  successful demo.

## Validation

- Test the `/demo` route, outer controls, iframe title, and missing-artifact
  state.
- Run Flutter analysis/tests and build the Web preview with its deployment
  base path.
- Build the Next.js app and Docker image; verify the image serves the preview
  entry point and Flutter assets at the expected path.
- Smoke-test the embedded dashboard and in-app navigation at 320px, 375px,
  768px, and desktop width, checking for clipping or horizontal overflow.
- Confirm Android continues to use production providers and that no existing
  uncommitted changes are overwritten.
