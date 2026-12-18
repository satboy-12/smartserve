-- SmartServe Sprint 1: least-privilege database permissions

-- 1. Remove broad direct table permissions.
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public
FROM PUBLIC, anon, authenticated, service_role;

-- 2. Remove broad sequence permissions.
REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public
FROM PUBLIC, anon, authenticated, service_role;

-- 3. Remove broad direct function execution permissions.
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public
FROM PUBLIC, anon, authenticated, service_role;

-- 4. Preserve schema access without granting CREATE.
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

-- 5. Public restaurant and menu reads.
GRANT SELECT ON TABLE
    public.restaurants,
    public.menu_categories,
    public.menu_items
TO anon, authenticated;

-- 6. Authenticated staff can read profiles.
GRANT SELECT ON TABLE public.staff_profiles
TO authenticated;

-- 7. Staff provisioning Edge Function permissions.
GRANT SELECT, INSERT ON TABLE public.staff_profiles
TO service_role;

-- 8. Restore only the required authenticated RPC permissions.
GRANT EXECUTE ON FUNCTION public.current_staff_restaurant_id()
TO authenticated;

GRANT EXECUTE ON FUNCTION public.current_staff_role()
TO authenticated;

GRANT EXECUTE ON FUNCTION public.is_staff_with_role(text[])
TO authenticated;

GRANT EXECUTE ON FUNCTION public.transition_order_status(uuid, text)
TO authenticated;

GRANT EXECUTE ON FUNCTION public.verify_counter_payment(uuid)
TO authenticated;

GRANT EXECUTE ON FUNCTION public.close_table_session(uuid)
TO authenticated;

GRANT EXECUTE ON FUNCTION public.update_table_request_status(uuid, text)
TO authenticated;

-- 9. Prevent excessive default privileges on future objects.
-- Restrict future objects created by the postgres migration role.

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon, authenticated, service_role;
