-- =============================================================================
-- SmartServe Security Hardening Migration
-- Addresses: Composite tenant FKs, single active session per table,
-- controlled RPCs for orders/payments/sessions/requests, strict RLS,
-- and SECURITY DEFINER privilege hardening.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Composite Unique Constraints & Tenant-Consistent Foreign Keys
-- -----------------------------------------------------------------------------
ALTER TABLE public.dining_tables
  ADD CONSTRAINT uq_dining_tables_id_restaurant UNIQUE (id, restaurant_id);

ALTER TABLE public.table_sessions
  ADD CONSTRAINT uq_table_sessions_id_restaurant UNIQUE (id, restaurant_id),
  ADD CONSTRAINT uq_table_sessions_id_table_restaurant UNIQUE (id, table_id, restaurant_id),
  ADD CONSTRAINT fk_table_sessions_table_restaurant
    FOREIGN KEY (table_id, restaurant_id)
    REFERENCES public.dining_tables(id, restaurant_id)
    ON DELETE CASCADE;

-- Prevent multiple active/bill_requested sessions for the same table
CREATE UNIQUE INDEX uq_table_sessions_one_active_per_table
  ON public.table_sessions(table_id)
  WHERE status IN ('active', 'bill_requested');

ALTER TABLE public.menu_categories
  ADD CONSTRAINT uq_menu_categories_id_restaurant UNIQUE (id, restaurant_id);

ALTER TABLE public.menu_items
  ADD CONSTRAINT uq_menu_items_id_restaurant UNIQUE (id, restaurant_id),
  ADD CONSTRAINT fk_menu_items_category_restaurant
    FOREIGN KEY (category_id, restaurant_id)
    REFERENCES public.menu_categories(id, restaurant_id)
    ON DELETE RESTRICT;

ALTER TABLE public.orders
  ADD CONSTRAINT uq_orders_id_restaurant UNIQUE (id, restaurant_id),
  ADD CONSTRAINT uq_orders_id_session_restaurant UNIQUE (id, table_session_id, restaurant_id),
  ADD CONSTRAINT fk_orders_table_restaurant
    FOREIGN KEY (table_id, restaurant_id)
    REFERENCES public.dining_tables(id, restaurant_id)
    ON DELETE RESTRICT,
  ADD CONSTRAINT fk_orders_session_table_restaurant
    FOREIGN KEY (table_session_id, table_id, restaurant_id)
    REFERENCES public.table_sessions(id, table_id, restaurant_id)
    ON DELETE RESTRICT;

ALTER TABLE public.order_items
  ADD CONSTRAINT fk_order_items_order_restaurant
    FOREIGN KEY (order_id, restaurant_id)
    REFERENCES public.orders(id, restaurant_id)
    ON DELETE CASCADE,
  ADD CONSTRAINT fk_order_items_menu_item_restaurant
    FOREIGN KEY (menu_item_id, restaurant_id)
    REFERENCES public.menu_items(id, restaurant_id)
    ON DELETE RESTRICT;

ALTER TABLE public.table_requests
  ADD CONSTRAINT fk_table_requests_session_table_restaurant
    FOREIGN KEY (table_session_id, table_id, restaurant_id)
    REFERENCES public.table_sessions(id, table_id, restaurant_id)
    ON DELETE CASCADE;

ALTER TABLE public.payments
  ADD CONSTRAINT fk_payments_session_restaurant
    FOREIGN KEY (table_session_id, restaurant_id)
    REFERENCES public.table_sessions(id, restaurant_id)
    ON DELETE RESTRICT,
  ADD CONSTRAINT fk_payments_order_session_restaurant
    FOREIGN KEY (order_id, table_session_id, restaurant_id)
    REFERENCES public.orders(id, table_session_id, restaurant_id)
    ON DELETE SET NULL;

-- -----------------------------------------------------------------------------
-- 2. Harden Existing SECURITY DEFINER Helper Functions
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.current_staff_restaurant_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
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
SET search_path = public, pg_temp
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
SET search_path = public, pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.staff_profiles
    WHERE user_id = auth.uid()
      AND is_active = TRUE
      AND role = ANY(allowed_roles)
  );
$$;

REVOKE ALL ON FUNCTION public.current_staff_restaurant_id() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.current_staff_role() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.is_staff_with_role(TEXT[]) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.current_staff_restaurant_id() TO authenticated;
GRANT EXECUTE ON FUNCTION public.current_staff_role() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_staff_with_role(TEXT[]) TO authenticated;

-- -----------------------------------------------------------------------------
-- 3. Controlled Server-Side RPCs (Orders, Payments, Sessions, Requests)
-- -----------------------------------------------------------------------------

-- 3a. Controlled order status transitions (protects monetary fields)
CREATE OR REPLACE FUNCTION public.transition_order_status(
  p_order_id UUID,
  p_next_status TEXT
)
RETURNS public.orders
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_staff public.staff_profiles%ROWTYPE;
  v_order public.orders%ROWTYPE;
BEGIN
  SELECT * INTO v_staff
  FROM public.staff_profiles
  WHERE user_id = auth.uid() AND is_active = TRUE
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unauthorized: active staff profile required';
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id AND restaurant_id = v_staff.restaurant_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found in your restaurant';
  END IF;

  IF p_next_status = 'accepted' AND v_order.status = 'placed' AND v_staff.role IN ('kitchen', 'admin') THEN
    UPDATE public.orders SET status = 'accepted', accepted_at = NOW() WHERE id = v_order.id RETURNING * INTO v_order;
  ELSIF p_next_status = 'preparing' AND v_order.status = 'accepted' AND v_staff.role IN ('kitchen', 'admin') THEN
    UPDATE public.orders SET status = 'preparing', preparing_at = NOW() WHERE id = v_order.id RETURNING * INTO v_order;
  ELSIF p_next_status = 'ready' AND v_order.status = 'preparing' AND v_staff.role IN ('kitchen', 'admin') THEN
    UPDATE public.orders SET status = 'ready', ready_at = NOW() WHERE id = v_order.id RETURNING * INTO v_order;
  ELSIF p_next_status = 'served' AND v_order.status = 'ready' AND v_staff.role IN ('waiter', 'admin') THEN
    UPDATE public.orders SET status = 'served', served_at = NOW() WHERE id = v_order.id RETURNING * INTO v_order;
  ELSIF p_next_status = 'cancelled' AND v_order.status IN ('placed', 'accepted') AND v_staff.role IN ('waiter', 'cashier', 'admin') THEN
    UPDATE public.orders SET status = 'cancelled', cancelled_at = NOW() WHERE id = v_order.id RETURNING * INTO v_order;
  ELSE
    RAISE EXCEPTION 'Invalid order status transition from % to % for role %', v_order.status, p_next_status, v_staff.role;
  END IF;

  RETURN v_order;
END;
$$;

REVOKE ALL ON FUNCTION public.transition_order_status(UUID, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.transition_order_status(UUID, TEXT) TO authenticated;

-- 3b. Secure counter-payment verification (online payments require service_role)
CREATE OR REPLACE FUNCTION public.verify_counter_payment(p_payment_id UUID)
RETURNS public.payments
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_staff public.staff_profiles%ROWTYPE;
  v_payment public.payments%ROWTYPE;
BEGIN
  SELECT * INTO v_staff
  FROM public.staff_profiles
  WHERE user_id = auth.uid() AND is_active = TRUE AND role IN ('cashier', 'admin')
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unauthorized: cashier or admin role required';
  END IF;

  SELECT * INTO v_payment
  FROM public.payments
  WHERE id = p_payment_id AND restaurant_id = v_staff.restaurant_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment not found in your restaurant';
  END IF;

  IF v_payment.payment_method <> 'counter' THEN
    RAISE EXCEPTION 'Online payments can only be verified by server-side webhook';
  END IF;

  IF v_payment.status <> 'pending' THEN
    RAISE EXCEPTION 'Only pending counter payments can be marked paid';
  END IF;

  UPDATE public.payments
  SET status = 'paid',
      verified_by = v_staff.id,
      paid_at = NOW()
  WHERE id = v_payment.id
  RETURNING * INTO v_payment;

  RETURN v_payment;
END;
$$;

REVOKE ALL ON FUNCTION public.verify_counter_payment(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.verify_counter_payment(UUID) TO authenticated;

-- 3c. Controlled table session closure
CREATE OR REPLACE FUNCTION public.close_table_session(p_session_id UUID)
RETURNS public.table_sessions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_staff public.staff_profiles%ROWTYPE;
  v_session public.table_sessions%ROWTYPE;
BEGIN
  SELECT * INTO v_staff
  FROM public.staff_profiles
  WHERE user_id = auth.uid() AND is_active = TRUE AND role IN ('waiter', 'cashier', 'admin')
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unauthorized: waiter, cashier, or admin role required';
  END IF;

  UPDATE public.table_sessions
  SET status = 'closed',
      closed_at = NOW()
  WHERE id = p_session_id
    AND restaurant_id = v_staff.restaurant_id
    AND status IN ('active', 'bill_requested')
  RETURNING * INTO v_session;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active table session not found in your restaurant';
  END IF;

  RETURN v_session;
END;
$$;

REVOKE ALL ON FUNCTION public.close_table_session(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.close_table_session(UUID) TO authenticated;

-- 3d. Controlled table request status update
CREATE OR REPLACE FUNCTION public.update_table_request_status(
  p_request_id UUID,
  p_next_status TEXT
)
RETURNS public.table_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_staff public.staff_profiles%ROWTYPE;
  v_req public.table_requests%ROWTYPE;
BEGIN
  SELECT * INTO v_staff
  FROM public.staff_profiles
  WHERE user_id = auth.uid() AND is_active = TRUE AND role IN ('waiter', 'cashier', 'admin')
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unauthorized: waiter, cashier, or admin role required';
  END IF;

  SELECT * INTO v_req
  FROM public.table_requests
  WHERE id = p_request_id AND restaurant_id = v_staff.restaurant_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Table request not found in your restaurant';
  END IF;

  IF p_next_status = 'acknowledged' AND v_req.status = 'pending' THEN
    UPDATE public.table_requests SET status = 'acknowledged' WHERE id = v_req.id RETURNING * INTO v_req;
  ELSIF p_next_status = 'resolved' AND v_req.status IN ('pending', 'acknowledged') THEN
    UPDATE public.table_requests
    SET status = 'resolved', resolved_by = v_staff.id, resolved_at = NOW()
    WHERE id = v_req.id
    RETURNING * INTO v_req;
  ELSE
    RAISE EXCEPTION 'Invalid table request transition from % to %', v_req.status, p_next_status;
  END IF;

  RETURN v_req;
END;
$$;

REVOKE ALL ON FUNCTION public.update_table_request_status(UUID, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_table_request_status(UUID, TEXT) TO authenticated;

-- -----------------------------------------------------------------------------
-- 4. Tighten RLS Policies
-- -----------------------------------------------------------------------------

-- Remove unrestricted direct UPDATE policies (now handled via RPCs)
DROP POLICY IF EXISTS "Authorized staff can update order status" ON public.orders;
DROP POLICY IF EXISTS "Cashier and admin can update payments" ON public.payments;
DROP POLICY IF EXISTS "Waiter, cashier, admin can update sessions" ON public.table_sessions;
DROP POLICY IF EXISTS "Waiter, cashier, admin can update table requests" ON public.table_requests;

-- Public menu security: require active restaurant & active category
DROP POLICY IF EXISTS "Public can view active menu categories" ON public.menu_categories;
CREATE POLICY "Public can view active menu categories"
  ON public.menu_categories FOR SELECT
  USING (
    is_active = TRUE
    AND EXISTS (
      SELECT 1 FROM public.restaurants r
      WHERE r.id = menu_categories.restaurant_id AND r.is_active = TRUE
    )
  );

DROP POLICY IF EXISTS "Public can view available menu items" ON public.menu_items;
CREATE POLICY "Public can view available menu items"
  ON public.menu_items FOR SELECT
  USING (
    is_available = TRUE
    AND EXISTS (
      SELECT 1 FROM public.restaurants r
      WHERE r.id = menu_items.restaurant_id AND r.is_active = TRUE
    )
    AND EXISTS (
      SELECT 1 FROM public.menu_categories c
      WHERE c.id = menu_items.category_id AND c.is_active = TRUE
    )
  );

-- Staff profile security: prevent privilege escalation & restaurant reassignment
DROP POLICY IF EXISTS "Admin can view and manage restaurant staff" ON public.staff_profiles;

CREATE POLICY "Admin can view restaurant staff"
  ON public.staff_profiles FOR SELECT
  TO authenticated
  USING (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['admin'])
  );

CREATE POLICY "Admin can create non-admin staff in own restaurant"
  ON public.staff_profiles FOR INSERT
  TO authenticated
  WITH CHECK (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['admin'])
    AND role <> 'admin'
  );

CREATE POLICY "Admin can update non-admin staff in own restaurant"
  ON public.staff_profiles FOR UPDATE
  TO authenticated
  USING (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['admin'])
    AND role <> 'admin'
  )
  WITH CHECK (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['admin'])
    AND role <> 'admin'
  );

CREATE POLICY "Admin can delete non-admin staff in own restaurant"
  ON public.staff_profiles FOR DELETE
  TO authenticated
  USING (
    restaurant_id = public.current_staff_restaurant_id()
    AND public.is_staff_with_role(ARRAY['admin'])
    AND role <> 'admin'
  );
