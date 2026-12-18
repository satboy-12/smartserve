-- SmartServe Sprint 1:
-- Prevent inactive staff from viewing their own staff profile.

DROP POLICY IF EXISTS "Staff can view own profile"
ON public.staff_profiles;

CREATE POLICY "Staff can view own profile"
ON public.staff_profiles
FOR SELECT
TO authenticated
USING (
    user_id = auth.uid()
    AND is_active = true
);
