-- =============================================================================
-- SmartServe Security Remediation Migration
-- Addresses:
--   1. Staff profile identity immutability & removal of unsafe client INSERT
--   2. Payment-to-order composite FK ON DELETE RESTRICT (fixes NOT NULL conflict)
--   3. Explicit REVOKE FROM PUBLIC, anon and GRANT TO authenticated on helpers
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Staff Profile Identity Protection
-- -----------------------------------------------------------------------------

-- Remove client-side INSERT policy so arbitrary auth.users cannot be attached
DROP POLICY IF EXISTS "Admin can create non-admin staff in own restaurant" ON public.staff_profiles;

-- Prevent changing user_id or restaurant_id on existing staff_profiles
CREATE OR REPLACE FUNCTION public.enforce_staff_profile_immutability()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.user_id IS DISTINCT FROM OLD.user_id THEN
    RAISE EXCEPTION 'staff_profiles.user_id is immutable';
  END IF;
  IF NEW.restaurant_id IS DISTINCT FROM OLD.restaurant_id THEN
    RAISE EXCEPTION 'staff_profiles.restaurant_id is immutable';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.enforce_staff_profile_immutability() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_staff_profiles_immutable_identity ON public.staff_profiles;
CREATE TRIGGER trg_staff_profiles_immutable_identity
  BEFORE UPDATE ON public.staff_profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_staff_profile_immutability();

-- -----------------------------------------------------------------------------
-- 2. Payment Foreign Key Correction
-- -----------------------------------------------------------------------------
ALTER TABLE public.payments
  DROP CONSTRAINT IF EXISTS fk_payments_order_session_restaurant;

ALTER TABLE public.payments
  ADD CONSTRAINT fk_payments_order_session_restaurant
    FOREIGN KEY (order_id, table_session_id, restaurant_id)
    REFERENCES public.orders(id, table_session_id, restaurant_id)
    ON DELETE RESTRICT;

-- -----------------------------------------------------------------------------
-- 3. Helper Function Privileges
-- -----------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION public.current_staff_restaurant_id() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.current_staff_role() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.is_staff_with_role(TEXT[]) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.current_staff_restaurant_id() TO authenticated;
GRANT EXECUTE ON FUNCTION public.current_staff_role() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_staff_with_role(TEXT[]) TO authenticated;
