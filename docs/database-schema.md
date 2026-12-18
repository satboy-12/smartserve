# SmartServe Database Schema

All tables use `UUID` primary keys (`gen_random_uuid()`), `created_at`, and `updated_at` timestamps maintained by `public.set_updated_at()`. Monetary values are stored in integer **paise** (`INR` minor units) to avoid floating-point rounding errors.

## Core Tables

1. `restaurants`: Tenant root (`id`, `name`, `slug`, `currency_code`, `tax_rate_bps`, `is_active`).
2. `dining_tables`: Physical tables scoped to `restaurant_id` (`table_number`, `capacity`, `is_active`).
3. `table_qr_tokens`: Stores SHA-256 `token_hash` (64-char hex) for table QR codes, `is_active`, and optional `expires_at`.
4. `table_sessions`: Active dining sessions created when a customer scans a valid QR token (`session_token_hash`, `status`, `expires_at`, `closed_at`).
5. `menu_categories`: Restaurant-scoped menu categories (`name`, `display_order`, `is_active`).
6. `menu_items`: Menu items linked to `category_id` and `restaurant_id` (`price_paise`, `is_available`).
7. `staff_profiles`: Maps `auth.users(id)` to `restaurant_id` and `role` (`kitchen`, `waiter`, `cashier`, `admin`).
8. `orders`: Order header (`status`, `subtotal_paise`, `tax_paise`, `total_paise`, lifecycle timestamps).
9. `order_items`: Order line items preserving `item_name_snapshot` and `unit_price_paise_snapshot`.
10. `table_requests`: Waiter assistance and bill requests (`request_type`, `status`, `resolved_by`).
11. `payments`: Payment records (`amount_paise`, `payment_method`, `status`, `provider`, `provider_payment_id`, `idempotency_key`).
