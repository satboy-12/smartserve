# SmartServe Security Model

## 1. Row Level Security (RLS)
- RLS is enabled on all 11 core tables in `supabase/migrations/20260101000002_rls_policies.sql` and hardened in `000003` and `000005`.
- Staff access is strictly scoped to `public.current_staff_restaurant_id()`.
- Role checks use `public.is_staff_with_role(allowed_roles)` (`SECURITY DEFINER`, `SET search_path = public, pg_temp`).
- Helper functions (`current_staff_restaurant_id`, `current_staff_role`, `is_staff_with_role`) have `EXECUTE` revoked from `PUBLIC` and `anon`, and granted only to `authenticated`.
- Direct `UPDATE` policies on `orders`, `payments`, `table_sessions`, and `table_requests` are removed; mutations go through validated `SECURITY DEFINER` RPCs (`transition_order_status`, `verify_counter_payment`, `close_table_session`, `update_table_request_status`).

## 2. Staff Provisioning & Identity Protection
- Client-side `INSERT` on `staff_profiles` is disabled by RLS.
- `trg_staff_profiles_immutable_identity` prevents modifying `user_id` or `restaurant_id` on existing `staff_profiles`.
- Authorized staff provisioning is handled server-side by the `provision-staff` Edge Function (`supabase/functions/provision-staff/index.ts`), which verifies an active `admin` caller and provisions non-admin staff scoped to the admin's restaurant.

## 3. Credential Hygiene
- Frontend (`apps/staff-web`) and mobile (`apps/customer-mobile`) only use `SUPABASE_ANON_KEY`.
- `SUPABASE_SERVICE_ROLE_KEY` is restricted to Supabase Edge Functions and server environments.

## 4. Customer & Token Boundaries
- Raw QR tokens and session tokens are never stored in plaintext; only 64-character SHA-256 hashes are persisted.
- Customers cannot directly query `table_qr_tokens`, `staff_profiles`, or other tables' `orders`.
- Public menu queries require active `restaurants`, active `menu_categories`, and available `menu_items`.

## 5. Manual Supabase Dashboard Configuration
- **Authentication -> Providers -> Email**: Disable public sign-ups (`enable_signup = false`) so only provisioned staff accounts can authenticate.
- **Authentication -> Settings**: Keep JWT expiry reasonable (e.g. `3600` seconds).
- **Edge Functions**: Store `SUPABASE_SERVICE_ROLE_KEY` and payment provider webhook secrets only in Supabase Secrets.
