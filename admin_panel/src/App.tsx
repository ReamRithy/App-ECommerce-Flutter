import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AdminLayout } from './components/layout/AdminLayout';
import { AuthProvider } from './context/AuthContext';
import { OrderProvider } from './context/OrderContext';
import { ThemeProvider } from './context/ThemeContext';
import { ToastProvider } from './context/ToastContext';
import { CategoriesPage } from './pages/CategoriesPage';
import { DashboardPage } from './pages/DashboardPage';
import { DishesPage } from './pages/DishesPage';
import { LoginPage } from './pages/LoginPage';
import { NotFoundPage } from './pages/NotFoundPage';
import { OrdersPage } from './pages/OrdersPage';
import { PromosPage } from './pages/PromosPage';
import { SettingsPage } from './pages/SettingsPage';
import { UnauthorizedPage } from './pages/UnauthorizedPage';
import { UsersPage } from './pages/UsersPage';
import { ProtectedRoute, PublicOnlyRoute, RoleGuard } from './routes/RouteGuards';

export function App() {
  return (
    <ThemeProvider>
      <ToastProvider>
        <AuthProvider>
          <OrderProvider>
            <BrowserRouter>
            <Routes>
              {/* Public-only routes: logged-in admins are redirected to /dashboard */}
              <Route element={<PublicOnlyRoute />}>
                <Route path="/login" element={<LoginPage />} />
              </Route>

              {/* Protected routes: require valid authenticated session */}
              <Route element={<ProtectedRoute />}>
                <Route element={<AdminLayout />}>
                  <Route index element={<Navigate to="/dashboard" replace />} />
                  <Route path="/dashboard" element={<DashboardPage />} />
                  <Route path="/orders" element={<OrdersPage />} />
                  <Route path="/dishes" element={<DishesPage />} />
                  <Route path="/categories" element={<CategoriesPage />} />

                  {/* RBAC: Manager & Super Admin */}
                  <Route element={<RoleGuard allowedRoles={['super_admin', 'manager']} />}>
                    <Route path="/promos" element={<PromosPage />} />
                    <Route path="/users" element={<UsersPage />} />
                  </Route>

                  {/* RBAC: Super Admin only */}
                  <Route element={<RoleGuard allowedRoles={['super_admin']} />}>
                    <Route path="/settings" element={<SettingsPage />} />
                  </Route>

                  <Route path="/unauthorized" element={<UnauthorizedPage />} />
                </Route>
              </Route>

              {/* Catch-all 404 */}
              <Route path="*" element={<NotFoundPage />} />
            </Routes>
            </BrowserRouter>
          </OrderProvider>
        </AuthProvider>
      </ToastProvider>
    </ThemeProvider>
  );
}

export default App;
