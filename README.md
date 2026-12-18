# SmartServe

QR-based Smart Restaurant Management System.

## Monorepo Structure

```text
smartserve/
  apps/
    customer-mobile/     # Flutter (Android & iOS)
    staff-web/           # React + TypeScript + Vite
  packages/
    shared-contracts/    # Shared TypeScript domain contracts
  supabase/
    migrations/          # PostgreSQL schema & RLS policies
    functions/           # Supabase Edge Functions (Sprint 2+)
    seed.sql             # Development seed data
  docs/                  # Architecture, schema, and security docs
```

## Setup & Environment Variables

1. Copy `.env.example` to `apps/staff-web/.env` and fill in your Supabase project URL and anon key:
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_ANON_KEY`
2. Apply database migrations in `supabase/migrations/` to your Supabase project (`supabase db push` or via Supabase SQL Editor).
3. Optionally load `supabase/seed.sql` for local/development sample data.

## Development Commands

- **Staff Web Dashboard**:
  - `npm run dev:web` — Start Vite dev server
  - `npm run typecheck:web` — Run TypeScript typecheck
  - `npm run build:web` — Production build
- **Shared Contracts**:
  - `npm run typecheck:contracts` — Run TypeScript typecheck
- **Customer Mobile (Flutter)**:
  - `cd apps/customer-mobile && flutter pub get`
  - `flutter analyze`
  - `flutter test`
  - `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`
