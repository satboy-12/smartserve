-- SmartServe Sprint 1: dining table read permission

-- Allow authenticated staff to read dining tables.
-- RLS restricts access to their own restaurant.

GRANT SELECT ON TABLE public.dining_tables
TO authenticated;
