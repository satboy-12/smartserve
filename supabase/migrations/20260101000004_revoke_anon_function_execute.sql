
-- SmartServe Security Hardening
-- Prevent anonymous users from executing privileged workflow functions.

REVOKE ALL ON FUNCTION public.transition_order_status(uuid, text)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION public.verify_counter_payment(uuid)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION public.close_table_session(uuid)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION public.update_table_request_status(uuid, text)
FROM PUBLIC, anon;

-- Explicitly preserve authenticated access.
GRANT EXECUTE ON FUNCTION public.transition_order_status(uuid, text)
TO authenticated;

GRANT EXECUTE ON FUNCTION public.verify_counter_payment(uuid)
TO authenticated;

GRANT EXECUTE ON FUNCTION public.close_table_session(uuid)
TO authenticated;

GRANT EXECUTE ON FUNCTION public.update_table_request_status(uuid, text)
TO authenticated;
