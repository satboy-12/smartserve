
import {
  createContext,
  useContext,
  useEffect,
  useRef,
  useState,
  type ReactNode,
} from 'react';
import type { Session } from '@supabase/supabase-js';
import { isSupabaseConfigured, supabase } from '../lib/supabase';

export type StaffRole = 'kitchen' | 'waiter' | 'cashier' | 'admin';

const STAFF_ROLES: readonly StaffRole[] = [
  'kitchen',
  'waiter',
  'cashier',
  'admin',
];

export interface StaffProfile {
  id: string;
  user_id: string;
  restaurant_id: string;
  full_name: string;
  role: StaffRole;
  is_active: boolean;
}

interface AuthContextValue {
  session: Session | null;
  profile: StaffProfile | null;
  loading: boolean;
  error: string | null;
  signIn: (
    email: string,
    password: string,
  ) => Promise<{ error: string | null }>;
  signOut: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | undefined>(undefined);

async function fetchActiveProfile(
  userId: string,
): Promise<{ profile: StaffProfile | null; error: string | null }> {
  if (!supabase) {
    return {
      profile: null,
      error: 'Supabase is not configured.',
    };
  }

  try {
    const { data, error: profileError } = await supabase
      .from('staff_profiles')
      .select('id, user_id, restaurant_id, full_name, role, is_active')
      .eq('user_id', userId)
      .eq('is_active', true)
      .maybeSingle();

    if (profileError) {
      return {
        profile: null,
        error: 'Unable to verify staff profile. Please try again.',
      };
    }

    if (
      !data ||
      data.user_id !== userId ||
      data.is_active !== true ||
      !STAFF_ROLES.includes(data.role as StaffRole)
    ) {
      return {
        profile: null,
        error: 'No valid active staff profile is linked to this account.',
      };
    }

    return {
      profile: data as StaffProfile,
      error: null,
    };
  } catch {
    return {
      profile: null,
      error: 'Unable to connect to the authentication service.',
    };
  }
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [session, setSession] = useState<Session | null>(null);
  const [profile, setProfile] = useState<StaffProfile | null>(null);
  const [loading, setLoading] = useState<boolean>(isSupabaseConfigured);
  const [error, setError] = useState<string | null>(null);

  const mountedRef = useRef(true);
  const requestSeqRef = useRef(0);
  const signingOutRef = useRef(false);

  useEffect(() => {
    mountedRef.current = true;

    if (!isSupabaseConfigured || !supabase) {
      return () => {
        mountedRef.current = false;
      };
    }

    const supabaseClient = supabase;
    let active = true;

    async function syncSession(nextSession: Session | null) {
      const seq = ++requestSeqRef.current;

      if (!nextSession?.user) {
        if (!active || !mountedRef.current || seq !== requestSeqRef.current) {
          return;
        }

        setSession(null);
        setProfile(null);
        setError(null);
        setLoading(false);
        return;
      }

      const result = await fetchActiveProfile(nextSession.user.id);

      if (!active || !mountedRef.current || seq !== requestSeqRef.current) {
        return;
      }

      if (!result.profile) {
        setSession(null);
        setProfile(null);
        setError(result.error);
        setLoading(false);

        if (!signingOutRef.current) {
          signingOutRef.current = true;

          void Promise.resolve().then(async () => {
            try {
              await supabaseClient.auth.signOut();
            } catch {
              // Local application state remains unauthenticated.
            } finally {
              signingOutRef.current = false;
            }
          });
        }

        return;
      }

      setSession(nextSession);
      setProfile(result.profile);
      setError(null);
      setLoading(false);
    }

    const { data: listener } = supabaseClient.auth.onAuthStateChange(
      (_event, nextSession) => {
        void syncSession(nextSession);
      },
    );

    void supabaseClient.auth
      .getSession()
      .then(({ data, error: sessionError }) => {
        if (!active || !mountedRef.current) {
          return;
        }

        if (sessionError) {
          setSession(null);
          setProfile(null);
          setError('Unable to restore your session. Please sign in again.');
          setLoading(false);
          return;
        }

        void syncSession(data.session);
      })
      .catch(() => {
        if (!active || !mountedRef.current) {
          return;
        }

        setSession(null);
        setProfile(null);
        setError('Unable to restore your session. Please sign in again.');
        setLoading(false);
      });

    return () => {
      active = false;
      mountedRef.current = false;
      requestSeqRef.current += 1;
      listener.subscription.unsubscribe();
    };
  }, []);

  async function signIn(
    email: string,
    password: string,
  ): Promise<{ error: string | null }> {
    if (!supabase) {
      return {
        error: 'Supabase is not configured. Check environment variables.',
      };
    }

    setError(null);

    try {
      const { data, error: authError } =
        await supabase.auth.signInWithPassword({
          email: email.trim(),
          password,
        });

      if (authError || !data.user || !data.session) {
        return {
          error: 'Invalid email or password. Please try again.',
        };
      }

      const result = await fetchActiveProfile(data.user.id);

      if (!result.profile) {
        setSession(null);
        setProfile(null);
        setError(result.error);

        await supabase.auth.signOut();

        return {
          error: result.error ?? 'Staff account is inactive or missing.',
        };
      }

      if (mountedRef.current) {
        setSession(data.session);
        setProfile(result.profile);
        setError(null);
      }

      return { error: null };
    } catch {
      const message =
        'Unable to sign in. Check your connection and try again.';

      if (mountedRef.current) {
        setError(message);
      }

      return { error: message };
    }
  }

  async function signOut(): Promise<void> {
    if (!supabase) {
      return;
    }

    try {
      const { error: signOutError } = await supabase.auth.signOut();

      if (signOutError) {
        throw signOutError;
      }

      if (mountedRef.current) {
        setSession(null);
        setProfile(null);
        setError(null);
      }
    } catch {
      if (mountedRef.current) {
        setError('Unable to sign out. Please try again.');
      }
    }
  }

  return (
    <AuthContext.Provider
      value={{
        session,
        profile,
        loading,
        error,
        signIn,
        signOut,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);

  if (!context) {
    throw new Error('useAuth must be used within an AuthProvider');
  }

  return context;
}
