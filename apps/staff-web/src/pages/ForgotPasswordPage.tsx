import { useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { ArrowLeft, ShieldCheck } from 'lucide-react';
import { supabase, isSupabaseConfigured } from '../lib/supabase';

export function ForgotPasswordPage() {
  const [email, setEmail] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setMessage(null);
    setError(null);

    if (!supabase) {
      setError('Password recovery is currently unavailable.');
      return;
    }

    setSubmitting(true);

    try {
      const { error: resetError } =
        await supabase.auth.resetPasswordForEmail(email.trim(), {
          redirectTo: `${window.location.origin}/reset-password`,
        });

      if (resetError) {
        setError('Unable to send the reset email. Please try again later.');
        return;
      }

      setMessage(
        'If an account exists for this email, a password-reset link has been sent. Check your inbox.',
      );
    } catch {
      setError('Unable to connect. Please check your connection and try again.');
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
            <h1>Forgot Password?</h1>
            <p className="muted-text">
              Recover access to your SmartServe staff account.
            </p>
          </div>
        </div>

        {error && (
          <div className="alert-banner" role="alert">
            {error}
          </div>
        )}

        {message && (
          <div className="success-banner" role="status">
            {message}
          </div>
        )}

        {!isSupabaseConfigured && (
          <div className="alert-banner">
            Password recovery is unavailable because Supabase is not configured.
          </div>
        )}

        <form onSubmit={handleSubmit} className="login-form">
          <label className="field">
            <span>Registered Work Email</span>
            <input
              type="email"
              required
              autoComplete="email"
              value={email}
              onChange={(event) => setEmail(event.target.value)}
              placeholder="staff@restaurant.com"
            />
          </label>

          <button
            type="submit"
            className="btn-primary"
            disabled={submitting || !isSupabaseConfigured}
          >
            {submitting ? 'Sending reset link...' : 'Send Reset Link'}
          </button>
        </form>

        <div className="auth-footer">
          <Link to="/login" className="auth-link">
            <ArrowLeft size={16} />
            Back to Sign In
          </Link>
        </div>
      </section>
    </main>
  );
}
