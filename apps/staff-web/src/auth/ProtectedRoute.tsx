import { Navigate, Outlet } from 'react-router-dom';
import { useAuth, type StaffRole } from './AuthContext';

interface ProtectedRouteProps {
  allowedRoles?: StaffRole[];
}

export function ProtectedRoute({ allowedRoles }: ProtectedRouteProps) {
  const { session, profile, loading } = useAuth();

  if (loading) {
    return (
      <div className="screen-center">
        <p className="muted-text">Verifying staff session...</p>
      </div>
    );
  }

  if (!session || !profile || !profile.is_active) {
    return <Navigate to="/login" replace />;
  }

  if (allowedRoles && !allowedRoles.includes(profile.role)) {
    return <Navigate to="/unauthorized" replace />;
  }

  return <Outlet />;
}
