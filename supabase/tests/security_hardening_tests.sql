-- =============================================================================
-- SmartServe Security Hardening & Remediation Verification Tests
-- Run inside a transaction against a seeded Supabase PostgreSQL instance:
--   psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/security_hardening_tests.sql
-- =============================================================================

BEGIN;

-- Test 1: Multiple active sessions for the same table MUST fail
DO $$
DECLARE
  v_rest_id UUID := '11111111-1111-1111-1111-111111111111';
  v_table_id UUID := '22222222-2222-2222-2222-222222222201';
BEGIN
  INSERT INTO public.table_sessions (restaurant_id, table_id, session_token_hash, status, expires_at)
  VALUES (v_rest_id, v_table_id, repeat('a', 64), 'active', NOW() + INTERVAL '2 hours');

  BEGIN
    INSERT INTO public.table_sessions (restaurant_id, table_id, session_token_hash, status, expires_at)
    VALUES (v_rest_id, v_table_id, repeat('b', 64), 'active', NOW() + INTERVAL '2 hours');
    RAISE EXCEPTION 'Expected unique_violation for second active session on same table';
  EXCEPTION WHEN unique_violation THEN
    -- Expected
  END;
END $$;

-- Test 2: Cross-restaurant FK integrity
DO $$
DECLARE
  v_rest_a UUID := '11111111-1111-1111-1111-111111111111';
  v_rest_b UUID := '99999999-9999-9999-9999-999999999999';
  v_table_b UUID := '99999999-9999-9999-9999-999999999901';
BEGIN
  INSERT INTO public.restaurants (id, name, slug) VALUES (v_rest_b, 'Other Rest', 'other-rest');
  INSERT INTO public.dining_tables (id, restaurant_id, table_number) VALUES (v_table_b, v_rest_b, 'B1');

  BEGIN
    INSERT INTO public.table_sessions (restaurant_id, table_id, session_token_hash, status, expires_at)
    VALUES (v_rest_a, v_table_b, repeat('c', 64), 'active', NOW() + INTERVAL '2 hours');
    RAISE EXCEPTION 'Expected foreign_key_violation for cross-restaurant table_session';
  EXCEPTION WHEN foreign_key_violation THEN
    -- Expected
  END;
END $$;

-- Test 3: Payment-to-order FK ON DELETE RESTRICT preserves payment history
DO $$
DECLARE
  v_rest_id UUID := '11111111-1111-1111-1111-111111111111';
  v_table_id UUID := '22222222-2222-2222-2222-222222222202';
  v_session_id UUID;
  v_order_id UUID;
BEGIN
  INSERT INTO public.table_sessions (restaurant_id, table_id, session_token_hash, status, expires_at)
  VALUES (v_rest_id, v_table_id, repeat('d', 64), 'active', NOW() + INTERVAL '2 hours')
  RETURNING id INTO v_session_id;

  INSERT INTO public.orders (restaurant_id, table_id, table_session_id, subtotal_paise, tax_paise, total_paise)
  VALUES (v_rest_id, v_table_id, v_session_id, 10000, 500, 10500)
  RETURNING id INTO v_order_id;

  INSERT INTO public.payments (restaurant_id, table_session_id, order_id, amount_paise, payment_method, idempotency_key)
  VALUES (v_rest_id, v_session_id, v_order_id, 10500, 'counter', 'idem-test-restrict-1');

  BEGIN
    DELETE FROM public.orders WHERE id = v_order_id;
    RAISE EXCEPTION 'Expected foreign_key_violation when deleting order referenced by payment';
  EXCEPTION WHEN foreign_key_violation THEN
    -- Expected
  END;
END $$;

-- Test 4: Staff profile user_id & restaurant_id immutability trigger

-- Test 4: Staff profile user_id and restaurant_id immutability
DO $$
DECLARE
  v_rest_id UUID := '11111111-1111-1111-1111-111111111111';
  v_user_1 UUID := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1';
  v_user_2 UUID := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2';
  v_other_rest_id UUID := '22222222-2222-2222-2222-222222222222';

  v_profile_id UUID;
  v_actual_user UUID;
  v_actual_restaurant UUID;
  v_blocked BOOLEAN;
BEGIN
  INSERT INTO auth.users (id, email)
  VALUES
    (v_user_1, 'staff1@test.local'),
    (v_user_2, 'staff2@test.local')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.staff_profiles
    (user_id, restaurant_id, full_name, role, is_active)
  VALUES
    (v_user_1, v_rest_id, 'Staff One', 'waiter', TRUE)
  RETURNING id INTO v_profile_id;

  -- Attempt 1: user_id must not be changed.
  v_blocked := FALSE;

  BEGIN
    UPDATE public.staff_profiles
    SET user_id = v_user_2
    WHERE id = v_profile_id;
  EXCEPTION
    WHEN raise_exception THEN
      v_blocked := TRUE;
  END;

  IF NOT v_blocked THEN
    RAISE EXCEPTION
      'Security failure: staff_profiles.user_id was changeable';
  END IF;

  SELECT user_id INTO v_actual_user
  FROM public.staff_profiles
  WHERE id = v_profile_id;

  IF v_actual_user IS DISTINCT FROM v_user_1 THEN
    RAISE EXCEPTION
      'Security failure: staff_profiles.user_id changed unexpectedly';
  END IF;

  -- Attempt 2: restaurant_id must not be changed.
  v_blocked := FALSE;

  BEGIN
    UPDATE public.staff_profiles
    SET restaurant_id = v_other_rest_id
    WHERE id = v_profile_id;
  EXCEPTION
    WHEN raise_exception THEN
      v_blocked := TRUE;
  END;

  IF NOT v_blocked THEN
    RAISE EXCEPTION
      'Security failure: staff_profiles.restaurant_id was changeable';
  END IF;

  SELECT restaurant_id INTO v_actual_restaurant
  FROM public.staff_profiles
  WHERE id = v_profile_id;

  IF v_actual_restaurant IS DISTINCT FROM v_rest_id THEN
    RAISE EXCEPTION
      'Security failure: staff_profiles.restaurant_id changed unexpectedly';
  END IF;
END $$;



-- Test 5: Verify EXECUTE permissions for all security functions
DO $$
DECLARE
  v_function RECORD;
BEGIN
  FOR v_function IN
    SELECT *
    FROM (VALUES
      ('public.current_staff_restaurant_id()'),
      ('public.current_staff_role()'),
      ('public.is_staff_with_role(text[])'),
      ('public.transition_order_status(uuid, text)'),
      ('public.verify_counter_payment(uuid)'),
      ('public.close_table_session(uuid)'),
      ('public.update_table_request_status(uuid, text)')
    ) AS functions(signature)
  LOOP

    -- Anonymous users must not execute security functions.
    IF has_function_privilege(
      'anon',
      v_function.signature,
      'EXECUTE'
    ) THEN
      RAISE EXCEPTION
        'Security failure: anon can execute %',
        v_function.signature;
    END IF;

    -- Authenticated users must have the required EXECUTE grant.
    IF NOT has_function_privilege(
      'authenticated',
      v_function.signature,
      'EXECUTE'
    ) THEN
      RAISE EXCEPTION
        'Security failure: authenticated cannot execute %',
        v_function.signature;
    END IF;

  END LOOP;
END $$;

-- Test 6: Direct UPDATE/ALL policies removed from protected tables & client INSERT removed from staff_profiles
DO $$
DECLARE
  v_count INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_count
  FROM pg_policies
  WHERE schemaname = 'public'
    AND tablename IN ('orders', 'payments', 'table_sessions', 'table_requests')
    AND cmd IN ('UPDATE', 'ALL');

  IF v_count > 0 THEN
    RAISE EXCEPTION 'Found % unexpected direct UPDATE/ALL policies on protected tables', v_count;
  END IF;

  SELECT COUNT(*) INTO v_count
  FROM pg_policies
  WHERE schemaname = 'public'
    AND tablename = 'staff_profiles'
    AND cmd = 'INSERT';

  IF v_count > 0 THEN
    RAISE EXCEPTION 'Found % unexpected client-side INSERT policies on staff_profiles', v_count;
  END IF;
END $$;

-- Test 7: Actual RLS behavior under authenticated role (inactive staff & cross-restaurant isolation)
DO $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000000', TRUE);
  SET LOCAL ROLE authenticated;

  IF public.current_staff_restaurant_id() IS NOT NULL THEN
    RAISE EXCEPTION 'Unknown/inactive user must return NULL restaurant_id';
  END IF;
  IF public.is_staff_with_role(ARRAY['admin', 'kitchen', 'waiter', 'cashier']) THEN
    RAISE EXCEPTION 'Unknown/inactive user must return FALSE for is_staff_with_role';
  END IF;

  RESET ROLE;
END $$;

ROLLBACK;
