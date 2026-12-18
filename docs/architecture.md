# SmartServe Architecture

SmartServe is a multi-tenant, QR-based restaurant ordering and management platform built as a monorepo.

## Monorepo Layout

- `apps/customer-mobile/`: Flutter (Android & iOS) customer application for QR scanning, menu browsing, ordering, and real-time tracking.
- `apps/staff-web/`: React + TypeScript + Vite web portal for Kitchen, Waiter, Cashier, and Admin roles.
- `packages/shared-contracts/`: Shared TypeScript domain types and enums.
- `supabase/`: PostgreSQL migrations, Row Level Security (RLS) policies, Edge Functions (upcoming sprints), and development seed data.
- `docs/`: Architecture, database schema, and security documentation.

## System Boundaries

1. **Client-Side (Flutter & React)**:
   - Uses only the public `SUPABASE_ANON_KEY`.
   - Never calculates authoritative order totals or payment statuses.
2. **Backend (Supabase PostgreSQL + Edge Functions)**:
   - Enforces tenant isolation and role-based access via RLS.
   - Server-side Edge Functions (Sprint 2+) will validate QR tokens, create expiring `table_sessions`, compute order totals from `menu_items.price_paise`, and verify payment webhooks.
