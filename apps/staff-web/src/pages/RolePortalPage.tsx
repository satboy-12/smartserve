import { LogOut } from 'lucide-react';
import { useAuth, type StaffRole } from '../auth/AuthContext';

interface RolePortalPageProps {
  roleTitle: string;
  expectedRole: StaffRole;
  sprintNote: string;
}

export function RolePortalPage({ roleTitle, expectedRole, sprintNote }: RolePortalPageProps) {
  const { profile, signOut } = useAuth();

  return (
    <div className="portal-shell">
      <header className="portal-header">
        <div>
          <strong>SmartServe</strong>
          <span className="role-pill">{expectedRole.toUpperCase()}</span>
        </div>
        <div className="portal-user">
          <span>{profile?.full_name}</span>
          <button type="button" className="btn-ghost" onClick={signOut}>
            <LogOut size={16} />
            Sign Out
          </button>
        </div>
      </header>

      <main className="portal-main">
        <div className="portal-card">
          <h1>{roleTitle}</h1>
          <p className="muted-text">{sprintNote}</p>
          <dl className="meta-grid">
            <div>
              <dt>Staff ID</dt>
              <dd>{profile?.id}</dd>
            </div>
            <div>
              <dt>Restaurant ID</dt>
              <dd>{profile?.restaurant_id}</dd>
            </div>
            <div>
              <dt>Authorized Role</dt>
              <dd>{profile?.role}</dd>
            </div>
          </dl>
        </div>
      </main>
    </div>
  );
}
