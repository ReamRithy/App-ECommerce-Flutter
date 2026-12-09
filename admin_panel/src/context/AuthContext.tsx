import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import {
  fetchAdminSession,
  loginAdmin,
  logoutAdmin,
  setUnauthorizedHandler,
} from '../services/api';
import type { AdminUser, UserRole } from '../types';

interface LoginInput {
  email: string;
  password: string;
  rememberMe: boolean;
}

interface AuthContextValue {
  user: AdminUser | null;
  isAuthenticated: boolean;
  isInitializing: boolean;
  login: (input: LoginInput) => Promise<void>;
  logout: () => Promise<void>;
  hasRole: (roles: UserRole[]) => boolean;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<AdminUser | null>(null);
  const [isInitializing, setIsInitializing] = useState(true);

  useEffect(() => {
    // Clean up any legacy token storage from earlier versions
    localStorage.removeItem('phum_yeung_admin_session');
    sessionStorage.removeItem('phum_yeung_admin_session');

    setUnauthorizedHandler(() => {
      setUser(null);
    });

    void (async () => {
      try {
        const res = await fetchAdminSession();
        setUser(res.authenticated ? res.user : null);
      } catch {
        setUser(null);
      } finally {
        setIsInitializing(false);
      }
    })();

    return () => setUnauthorizedHandler(null);
  }, []);

  const login = useCallback(async ({ email, password, rememberMe }: LoginInput) => {
    const session = await loginAdmin({
      email: email.trim().toLowerCase(),
      password,
      rememberMe,
    });
    setUser(session.user);
  }, []);

  const logout = useCallback(async () => {
    try {
      await logoutAdmin();
    } finally {
      setUser(null);
    }
  }, []);

  const hasRole = useCallback(
    (roles: UserRole[]) => {
      if (!user) return false;
      return roles.includes(user.role);
    },
    [user],
  );

  const value = useMemo<AuthContextValue>(
    () => ({
      user,
      isAuthenticated: Boolean(user),
      isInitializing,
      login,
      logout,
      hasRole,
    }),
    [user, isInitializing, login, logout, hasRole],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}
