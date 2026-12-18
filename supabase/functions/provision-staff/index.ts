// =============================================================================
// SmartServe Edge Function: provision-staff
// Trusted server-side staff provisioning (requires active admin caller).
// =============================================================================

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';

const ALLOWED_ROLES = new Set(['kitchen', 'waiter', 'cashier']);

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY');
  const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

  if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceKey) {
    return new Response(JSON.stringify({ error: 'Server configuration error' }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const authHeader = req.headers.get('Authorization');
  if (!authHeader) {
    return new Response(JSON.stringify({ error: 'Missing Authorization header' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  // 1. Verify caller identity using their JWT
  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });

  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) {
    return new Response(JSON.stringify({ error: 'Invalid or expired token' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  // 2. Verify caller is an active admin using service_role
  const adminClient = createClient(supabaseUrl, supabaseServiceKey);

  const { data: callerProfile, error: callerError } = await adminClient
    .from('staff_profiles')
    .select('id, restaurant_id, role, is_active')
    .eq('user_id', userData.user.id)
    .eq('is_active', true)
    .maybeSingle();

  if (callerError || !callerProfile || callerProfile.role !== 'admin') {
    return new Response(JSON.stringify({ error: 'Forbidden: active admin required' }), {
      status: 403,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  // 3. Validate request payload
  let body: { email?: string; password?: string; full_name?: string; role?: string };
  try {
    body = await req.json();
  } catch {
    return new Response(JSON.stringify({ error: 'Invalid JSON body' }), {
      status: 400,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const email = body.email?.trim().toLowerCase();
  const password = body.password;
  const fullName = body.full_name?.trim();
  const role = body.role?.trim();

  if (!email || !password || password.length < 8 || !fullName || !role || !ALLOWED_ROLES.has(role)) {
    return new Response(
      JSON.stringify({ error: 'Invalid input: email, password (>=8 chars), full_name, and non-admin role required' }),
      { status: 400, headers: { 'Content-Type': 'application/json' } },
    );
  }

  // 4. Create auth user and scoped staff_profile
  const { data: createdUser, error: createUserError } = await adminClient.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
  });

  if (createUserError || !createdUser.user) {
    return new Response(JSON.stringify({ error: createUserError?.message ?? 'Failed to create user' }), {
      status: 400,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const { data: staffProfile, error: profileInsertError } = await adminClient
    .from('staff_profiles')
    .insert({
      user_id: createdUser.user.id,
      restaurant_id: callerProfile.restaurant_id,
      full_name: fullName,
      role,
      is_active: true,
    })
    .select('id, user_id, restaurant_id, full_name, role, is_active')
    .single();

  if (profileInsertError) {
    await adminClient.auth.admin.deleteUser(createdUser.user.id);
    return new Response(JSON.stringify({ error: 'Failed to create staff profile' }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  return new Response(JSON.stringify({ staff_profile: staffProfile }), {
    status: 201,
    headers: { 'Content-Type': 'application/json' },
  });
});
