-- =============================================================================
-- SmartServe Row Level Security (RLS) Policies
-- Sprint 1: Restaurant-scoped isolation, role-based access, customer boundaries
-- =============================================================================

-- Helper functions (SECURITY DEFINER to avoid recursive RLS lookups)
CREATE OR REPLACE FUNCTION public.current_staff_restaurant_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT restaurant_id
  FROM public.staff_profiles
  WHERE user_id = auth.uid()
    AND is_active = TRUE
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.current_staff_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role
  FROM public.staff_profiles
  WHERE user_id = auth.uid()
    AND is_active = TRUE
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.is_staff_with_role(allowed_roles TEXT[])
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.staff_profiles
    WHERE user_id = auth.uid()
      AND is_active = TRUE
      AND role = ANY(allowed_roles)
  );
$$;

-- Enable RLS on all core tables
ALTER TABLE public.restaurants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dining_tables ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.table_qr_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.table_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.menu_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.menu_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.table_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 1. restaurants
-- -----------------------------------------------------------------------------
CREATE POLICY "Public can view active restaurants"
  ON public.restaurants FOR SELECT
  USING (is_active = TRUE);

CREATE POLICY "Admin can update own restaurant"
  ON public.restaurants FOR UPDATE
  TO authenticated
  USING (id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']))
  WITH CHECK (id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']));

-- -----------------------------------------------------------------------------
-- 2. dining_tables
-- -----------------------------------------------------------------------------
CREATE POLICY "Staff can view own restaurant tables"
  ON public.dining_tables FOR SELECT
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id());

CREATE POLICY "Admin can manage own restaurant tables"
  ON public.dining_tables FOR ALL
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']))
  WITH CHECK (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']));

-- -----------------------------------------------------------------------------
-- 3. table_qr_tokens (Admin only; customers validate via Edge Functions)
-- -----------------------------------------------------------------------------
CREATE POLICY "Admin can manage QR tokens"
  ON public.table_qr_tokens FOR ALL
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']))
  WITH CHECK (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']));

-- -----------------------------------------------------------------------------
-- 4. table_sessions
-- -----------------------------------------------------------------------------
CREATE POLICY "Staff can view own restaurant sessions"
  ON public.table_sessions FOR SELECT
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id());

CREATE POLICY "Waiter, cashier, admin can update sessions"
  ON public.table_sessions FOR UPDATE
  TO authenticated
  USING (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['waiter', 'cashier', 'admin'])
  )
  WITH CHECK (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['waiter', 'cashier', 'admin'])
  );

-- -----------------------------------------------------------------------------
-- 5. menu_categories
-- -----------------------------------------------------------------------------
CREATE POLICY "Public can view active menu categories"
  ON public.menu_categories FOR SELECT
  USING (is_active = TRUE);

CREATE POLICY "Staff can view all own restaurant categories"
  ON public.menu_categories FOR SELECT
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id());

CREATE POLICY "Admin can manage menu categories"
  ON public.menu_categories FOR ALL
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']))
  WITH CHECK (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']));

-- -----------------------------------------------------------------------------
-- 6. menu_items
-- -----------------------------------------------------------------------------
CREATE POLICY "Public can view available menu items"
  ON public.menu_items FOR SELECT
  USING (is_available = TRUE);

CREATE POLICY "Staff can view all own restaurant menu items"
  ON public.menu_items FOR SELECT
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id());

CREATE POLICY "Admin can manage menu items"
  ON public.menu_items FOR ALL
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']))
  WITH CHECK (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']));

-- -----------------------------------------------------------------------------
-- 7. staff_profiles
-- -----------------------------------------------------------------------------
CREATE POLICY "Staff can view own profile"
  ON public.staff_profiles FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "Admin can view and manage restaurant staff"
  ON public.staff_profiles FOR ALL
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']))
  WITH CHECK (restaurant_id = public.current_staff_restaurant_id() AND public.is_staff_with_role(ARRAY['admin']));

-- -----------------------------------------------------------------------------
-- 8. orders
-- -----------------------------------------------------------------------------
CREATE POLICY "Staff can view own restaurant orders"
  ON public.orders FOR SELECT
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id());

CREATE POLICY "Authorized staff can update order status"
  ON public.orders FOR UPDATE
  TO authenticated
  USING (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['kitchen', 'waiter', 'cashier', 'admin'])
  )
  WITH CHECK (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['kitchen', 'waiter', 'cashier', 'admin'])
  );

-- -----------------------------------------------------------------------------
-- 9. order_items
-- -----------------------------------------------------------------------------
CREATE POLICY "Staff can view own restaurant order items"
  ON public.order_items FOR SELECT
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id());

-- -----------------------------------------------------------------------------
-- 10. table_requests
-- -----------------------------------------------------------------------------
CREATE POLICY "Staff can view own restaurant table requests"
  ON public.table_requests FOR SELECT
  TO authenticated
  USING (restaurant_id = public.current_staff_restaurant_id());

CREATE POLICY "Waiter, cashier, admin can update table requests"
  ON public.table_requests FOR UPDATE
  TO authenticated
  USING (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['waiter', 'cashier', 'admin'])
  )
  WITH CHECK (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['waiter', 'cashier', 'admin'])
  );

-- -----------------------------------------------------------------------------
-- 11. payments
-- -----------------------------------------------------------------------------
CREATE POLICY "Waiter, cashier, admin can view restaurant payments"
  ON public.payments FOR SELECT
  TO authenticated
  USING (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['waiter', 'cashier', 'admin'])
  );

CREATE POLICY "Cashier and admin can update payments"
  ON public.payments FOR UPDATE
  TO authenticated
  USING (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['cashier', 'admin'])
  )
  WITH CHECK (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['cashier', 'admin'])
  );
