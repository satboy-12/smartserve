import { Link } from 'react-router-dom';
import { useAuth } from '../auth/AuthContext';

export function UnauthorizedPage() {
  const { signOut } = useAuth();

  return (
    <div className="screen-center">
      <div className="portal-card" style={{ maxWidth: 420 }}>
        <h1>Access Restricted</h1>
        <p className="muted-text">
          Your staff role does not have permission to view this section.
        </p>
        <div style={{ display: 'flex', gap: 12, marginTop: 16 }}>
          <Link to="/login" className="btn-primary">
            Back to Login
          </Link>
          <button type="button" className="btn-ghost" onClick={signOut}>
            Sign Out
          </button>
        </div>
      </div>
    </div>
  );
}
