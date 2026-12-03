# Freshly

Freshly is an Android-first household food inventory system with a Next.js web client,
Go modular monolith API, PostgreSQL RLS database, and internal FastAPI AI service.

## Local development

Docker is the preferred reproducible setup:

```bash
cp services/api/.env.example services/api/.env
cp services/ai/.env.example services/ai/.env
docker compose up --build
```

Services:

- Web: <http://localhost:3000>
- API: <http://localhost:8080>
- AI: <http://127.0.0.1:8001>
- PostgreSQL: `127.0.0.1:5432`

The Compose setup creates the `freshly_app` non-superuser role, applies migrations
in filename order, and starts the API only after migrations complete.

To run the web app directly with the interactive mobile demo:

```bash
cd apps/web
pnpm install --frozen-lockfile
pnpm preview:prepare
pnpm dev
```

Open <http://localhost:3000/demo>. The preview uses local sample data and does not
connect to the API. Camera and scanner features are unavailable in the browser.
The generated Flutter assets under `apps/web/public/mobile-preview/` are ignored
by Git.

## Verification

```bash
cd services/api && go test ./...
cd services/ai && python -m pytest -q
cd apps/web && pnpm test && pnpm typecheck && pnpm lint && pnpm build
```

Flutter verification requires Flutter 3.32 or newer:

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
```

## Safety

Freshly uses deterministic expiry rules for inventory priorities and does not certify
food safety. AI scanner output remains a non-authoritative candidate until an
authenticated household member confirms it.
