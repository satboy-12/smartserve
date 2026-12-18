import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AuthProvider } from './auth/AuthContext';
import { ProtectedRoute } from './auth/ProtectedRoute';
import { LoginPage } from './pages/LoginPage';
import { ForgotPasswordPage } from './pages/ForgotPasswordPage';
import { ResetPasswordPage } from './pages/ResetPasswordPage';
import { RolePortalPage } from './pages/RolePortalPage';
import { UnauthorizedPage } from './pages/UnauthorizedPage';

export function App() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <Routes>
          <Route path="/login" element={<LoginPage />} />
          <Route path="/forgot-password" element={<ForgotPasswordPage />} />
          <Route path="/reset-password" element={<ResetPasswordPage />} />
          <Route path="/unauthorized" element={<UnauthorizedPage />} />

          <Route element={<ProtectedRoute allowedRoles={['kitchen', 'admin']} />}>
            <Route
              path="/kitchen"
              element={
                <RolePortalPage
                  roleTitle="Kitchen Display System"
                  expectedRole="kitchen"
                  sprintNote="Authenticated shell ready. Real-time order queue will be implemented in Sprint 3."
                />
              }
            />
          </Route>

          <Route element={<ProtectedRoute allowedRoles={['waiter', 'admin']} />}>
            <Route
              path="/waiter"
              element={
                <RolePortalPage
                  roleTitle="Waiter Operations"
                  expectedRole="waiter"
                  sprintNote="Authenticated shell ready. Table sessions & requests will be implemented in Sprint 3."
                />
              }
            />
          </Route>

          <Route element={<ProtectedRoute allowedRoles={['cashier', 'admin']} />}>
            <Route
              path="/cashier"
              element={
                <RolePortalPage
                  roleTitle="Cashier & Billing"
                  expectedRole="cashier"
                  sprintNote="Authenticated shell ready. Billing & payment verification will be implemented in Sprint 5."
                />
              }
            />
          </Route>

          <Route element={<ProtectedRoute allowedRoles={['admin']} />}>
            <Route
              path="/admin"
              element={
                <RolePortalPage
                  roleTitle="Restaurant Administration"
                  expectedRole="admin"
                  sprintNote="Authenticated shell ready. Restaurant, table, QR, and menu management will be expanded in upcoming sprints."
                />
              }
            />
          </Route>

          <Route path="*" element={<Navigate to="/login" replace />} />
        </Routes>
      </AuthProvider>
    </BrowserRouter>
  );
}

export default App;
