import { useEffect, useState, type FormEvent } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { ArrowLeft, ShieldCheck } from 'lucide-react';
import type { Session } from '@supabase/supabase-js';
import { supabase, isSupabaseConfigured } from '../lib/supabase';

export function ResetPasswordPage() {
  const navigate = useNavigate();

  const [session, setSession] = useState<Session | null>(null);
  const [checking, setChecking] = useState<boolean>(Boolean(supabase));
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(
    supabase ? null : 'Password recovery is not configured.',
  );
  const [success, setSuccess] = useState<string | null>(null);

  useEffect(() => {
    if (!supabase) return;

    let active = true;

    const {
      data: { subscription },
    } = supabase.auth.onAuthStateChange((_event, nextSession) => {
      if (!active) return;

      if (nextSession) {
        setSession(nextSession);
        setError(null);
      }
    });

    void supabase.auth
      .getSession()
      .then(({ data, error: sessionError }) => {
        if (!active) return;

        if (sessionError || !data.session) {
          setSession(null);
          setError(
            'This password-reset link is invalid or expired. Please request a new link.',
          );
        } else {
          setSession(data.session);
          setError(null);
        }

        setChecking(false);
      })
      .catch(() => {
        if (!active) return;

        setSession(null);
        setError('Unable to verify your reset link. Please request a new one.');
        setChecking(false);
      });

    return () => {
      active = false;
      subscription.unsubscribe();
    };
  }, []);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setSuccess(null);

    if (!supabase || !session) {
      setError('Your reset session is invalid. Request a new reset link.');
      return;
    }

    if (password.length < 8) {
      setError('Your password must contain at least 8 characters.');
      return;
    }

    if (password !== confirmPassword) {
      setError('The passwords do not match.');
      return;
    }

    setSubmitting(true);

    try {
      const { error: updateError } = await supabase.auth.updateUser({
        password,
      });

      if (updateError) {
        setError(
          'Unable to update your password. Your reset link may have expired.',
        );
        return;
      }

      setSuccess('Your password has been updated successfully.');

      await supabase.auth.signOut();

      window.setTimeout(() => {
        navigate('/login', { replace: true });
      }, 1200);
    } catch {
      setError(
        'Something went wrong. Please request a new reset link if needed.',
      );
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
            <h1>Reset Password</h1>
            <p className="muted-text">
              Create a new password for your staff account.
            </p>
          </div>
        </div>

        {checking && (
          <p className="muted-text" role="status">
            Verifying your password-reset link...
          </p>
        )}

        {!checking && error && (
          <div className="alert-banner" role="alert">
            {error}
          </div>
        )}

        {success && (
          <div className="success-banner" role="status">
            {success}
          </div>
        )}

        {!checking && session && !success && (
          <form onSubmit={handleSubmit} className="login-form">
            <label className="field">
              <span>New Password</span>
              <input
                type="password"
                required
                minLength={8}
                autoComplete="new-password"
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                placeholder="Enter your new password"
              />
            </label>

            <label className="field">
              <span>Confirm New Password</span>
              <input
                type="password"
                required
                minLength={8}
                autoComplete="new-password"
                value={confirmPassword}
                onChange={(event) => setConfirmPassword(event.target.value)}
                placeholder="Confirm your new password"
              />
            </label>

            <p className="muted-text password-hint">
              Use at least 8 characters. Your Supabase Auth password policy
              may require additional complexity.
            </p>

            <button
              type="submit"
              className="btn-primary"
              disabled={submitting || !isSupabaseConfigured}
            >
              {submitting ? 'Updating password...' : 'Update Password'}
            </button>
          </form>
        )}

        {!checking && !session && (
          <div className="auth-footer">
            <Link to="/forgot-password" className="auth-link">
              Request a new reset link
            </Link>
          </div>
        )}

        {success && (
          <div className="auth-footer">
            <Link to="/login" className="auth-link">
              Continue to Sign In
            </Link>
          </div>
        )}

        {!success && (
          <div className="auth-footer">
            <Link to="/login" className="auth-link">
              <ArrowLeft size={16} />
              Back to Sign In
            </Link>
          </div>
        )}
      </section>
    </main>
  );
}
