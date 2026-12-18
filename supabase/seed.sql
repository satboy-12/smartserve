-- =============================================================================
-- SmartServe DEVELOPMENT Seed Data
-- WARNING: For local/development use only. Do NOT run in production.
-- =============================================================================

INSERT INTO public.restaurants (id, name, slug, currency_code, tax_rate_bps, is_active)
VALUES (
  '11111111-1111-1111-1111-111111111111',
  'SmartServe Bistro (Dev)',
  'smartserve-bistro-dev',
  'INR',
  500,
  TRUE
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.dining_tables (id, restaurant_id, table_number, capacity, is_active)
VALUES
  ('22222222-2222-2222-2222-222222222201', '11111111-1111-1111-1111-111111111111', 'T1', 2, TRUE),
  ('22222222-2222-2222-2222-222222222202', '11111111-1111-1111-1111-111111111111', 'T2', 4, TRUE),
  ('22222222-2222-2222-2222-222222222203', '11111111-1111-1111-1111-111111111111', 'T3', 4, TRUE),
  ('22222222-2222-2222-2222-222222222204', '11111111-1111-1111-1111-111111111111', 'T4', 6, TRUE)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.menu_categories (id, restaurant_id, name, display_order, is_active)
VALUES
  ('33333333-3333-3333-3333-333333333301', '11111111-1111-1111-1111-111111111111', 'Starters', 1, TRUE),
  ('33333333-3333-3333-3333-333333333302', '11111111-1111-1111-1111-111111111111', 'Mains', 2, TRUE),
  ('33333333-3333-3333-3333-333333333303', '11111111-1111-1111-1111-111111111111', 'Beverages', 3, TRUE)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.menu_items (id, restaurant_id, category_id, name, description, price_paise, is_available)
VALUES
  ('44444444-4444-4444-4444-444444444401', '11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333301', 'Crispy Paneer Tikka', 'Char-grilled cottage cheese with mint chutney.', 28000, TRUE),
  ('44444444-4444-4444-4444-444444444402', '11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333301', 'Tomato Basil Soup', 'Roasted tomato soup with garlic croutons.', 18000, TRUE),
  ('44444444-4444-4444-4444-444444444403', '11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333302', 'Butter Chicken & Naan', 'Classic creamy tomato gravy with two butter naans.', 42000, TRUE),
  ('44444444-4444-4444-4444-444444444404', '11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333302', 'Veg Dum Biryani', 'Fragrant basmati rice cooked with seasonal vegetables and raita.', 34000, TRUE),
  ('44444444-4444-4444-4444-444444444405', '11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333303', 'Fresh Lime Soda', 'Sweet & salted sparkling lime cooler.', 11000, TRUE),
  ('44444444-4444-4444-4444-444444444406', '11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333303', 'Masala Chai', 'Spiced Indian milk tea.', 8000, TRUE)
ON CONFLICT (id) DO NOTHING;
