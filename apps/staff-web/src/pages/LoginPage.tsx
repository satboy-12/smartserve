import { useState, type FormEvent } from 'react';
import { Link, Navigate } from 'react-router-dom';
import { ShieldCheck } from 'lucide-react';
import { useAuth } from '../auth/AuthContext';
import { isSupabaseConfigured } from '../lib/supabase';

const ROLE_HOME: Record<string, string> = {
  kitchen: '/kitchen',
  waiter: '/waiter',
  cashier: '/cashier',
  admin: '/admin',
};

export function LoginPage() {
  const { session, profile, error: authError, signIn } = useAuth();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);

  if (session && profile) {
    return <Navigate to={ROLE_HOME[profile.role] ?? '/unauthorized'} replace />;
  }

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setFormError(null);
    setSubmitting(true);

    try {
      const { error } = await signIn(email, password);

      if (error) {
        setFormError(error);
      }
    } catch {
      setFormError('Unable to sign in. Please try again.');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <main className="login-shell">
      <section className="login-card">
        <div className="login-header">
          <div className="brand-mark">
            <ShieldCheck size={22} />
          </div>
          <div>
            <h1>SmartServe Staff</h1>
            <p className="muted-text">
              Sign in with your restaurant staff credentials
            </p>
          </div>
        </div>

        {!isSupabaseConfigured && (
          <div className="alert-banner">
            Supabase environment variables are missing. Set{' '}
            <code>VITE_SUPABASE_URL</code> and{' '}
            <code>VITE_SUPABASE_ANON_KEY</code>.
          </div>
        )}

        {(formError || authError) && (
          <div className="alert-banner" role="alert">
            {formError ?? authError}
          </div>
        )}

        <form onSubmit={handleSubmit} className="login-form">
          <label className="field">
            <span>Work Email</span>
            <input
              type="email"
              required
              autoComplete="email"
              value={email}
              onChange={(event) => setEmail(event.target.value)}
              placeholder="staff@restaurant.com"
            />
          </label>

          <label className="field">
            <span>Password</span>
            <input
              type="password"
              required
              autoComplete="current-password"
              value={password}
              onChange={(event) => setPassword(event.target.value)}
              placeholder="Enter your password"
            />
          </label>

          <div className="forgot-password-row">
            <Link to="/forgot-password" className="auth-link">
              Forgot password?
            </Link>
          </div>

          <button
            type="submit"
            className="btn-primary"
            disabled={submitting || !isSupabaseConfigured}
          >
            {submitting ? 'Signing in...' : 'Sign In'}
          </button>
        </form>
      </section>
    </main>
  );
}
