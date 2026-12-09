import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import { fetchAdminMe, loginAdmin, SESSION_KEY } from '../services/api';
import type { AdminUser, AuthSession, UserRole } from '../types';

interface LoginInput {
  email: string;
  password: string;
  rememberMe: boolean;
}

interface AuthContextValue {
  session: AuthSession | null;
  user: AdminUser | null;
  isAuthenticated: boolean;
  isInitializing: boolean;
  login: (input: LoginInput) => Promise<void>;
  logout: () => void;
  hasRole: (roles: UserRole[]) => boolean;
}

const AuthContext = createContext<AuthContextValue | null>(null);

function readStoredSession(): AuthSession | null {
  try {
    const raw =
      localStorage.getItem(SESSION_KEY) ?? sessionStorage.getItem(SESSION_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as AuthSession;
    if (!parsed?.token || !parsed?.user || !parsed?.expiresAt) return null;
    if (Date.now() > parsed.expiresAt) {
      localStorage.removeItem(SESSION_KEY);
      sessionStorage.removeItem(SESSION_KEY);
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [session, setSession] = useState<AuthSession | null>(null);
  const [isInitializing, setIsInitializing] = useState(true);

  useEffect(() => {
    const restored = readStoredSession();
    if (!restored) {
      setIsInitializing(false);
      return;
    }
    setSession(restored);
    // Verify JWT and sync fresh role/status from Firestore `/api/admin/auth/me`
    void (async () => {
      try {
        const freshUser = await fetchAdminMe();
        setSession((prev) => (prev ? { ...prev, user: freshUser } : prev));
      } catch {
        localStorage.removeItem(SESSION_KEY);
        sessionStorage.removeItem(SESSION_KEY);
        setSession(null);
      } finally {
        setIsInitializing(false);
      }
    })();
  }, []);

  useEffect(() => {
    if (!session) return;
    const msRemaining = session.expiresAt - Date.now();
    if (msRemaining <= 0) {
      localStorage.removeItem(SESSION_KEY);
      sessionStorage.removeItem(SESSION_KEY);
      setSession(null);
      return;
    }
    const timer = setTimeout(() => {
      localStorage.removeItem(SESSION_KEY);
      sessionStorage.removeItem(SESSION_KEY);
      setSession(null);
    }, msRemaining);
    return () => clearTimeout(timer);
  }, [session]);

  const login = useCallback(async ({ email, password, rememberMe }: LoginInput) => {
    const nextSession = await loginAdmin({
      email: email.trim().toLowerCase(),
      password,
      rememberMe,
    });

    localStorage.removeItem(SESSION_KEY);
    sessionStorage.removeItem(SESSION_KEY);
    const storage = rememberMe ? localStorage : sessionStorage;
    storage.setItem(SESSION_KEY, JSON.stringify(nextSession));

    setSession(nextSession);
  }, []);

  const logout = useCallback(() => {
    localStorage.removeItem(SESSION_KEY);
    sessionStorage.removeItem(SESSION_KEY);
    setSession(null);
  }, []);

  const hasRole = useCallback(
    (roles: UserRole[]) => {
      if (!session?.user) return false;
      return roles.includes(session.user.role);
    },
    [session],
  );

  const value = useMemo<AuthContextValue>(
    () => ({
      session,
      user: session?.user ?? null,
      isAuthenticated: Boolean(session?.user),
      isInitializing,
      login,
      logout,
      hasRole,
    }),
    [session, isInitializing, login, logout, hasRole],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}
