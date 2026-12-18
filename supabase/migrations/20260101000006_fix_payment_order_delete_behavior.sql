
-- SmartServe: Fix conflicting payment/order foreign keys
-- Preserve payment history when an order is deleted.

ALTER TABLE public.payments
DROP CONSTRAINT IF EXISTS payments_order_id_fkey;

-- Keep the composite ON DELETE RESTRICT constraint.
-- fk_payments_order_session_restaurant remains unchanged.

