import { useEffect, useState, type FormEvent } from 'react';
import { Shield, UserPlus } from 'lucide-react';
import { Modal } from '../components/ui/Modal';
import { ErrorState, TableSkeleton } from '../components/ui/StateViews';
import { useAuth } from '../context/AuthContext';
import { useToast } from '../context/ToastContext';
import {
  createAdminUser,
  fetchAdminUsers,
  updateAdminUserRole,
} from '../services/api';
import type { AdminUser, UserRole } from '../types';

export function UsersPage() {
  const { user: currentUser } = useAuth();
  const { pushToast } = useToast();
  const [users, setUsers] = useState<AdminUser[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [inviteOpen, setInviteOpen] = useState(false);
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [role, setRole] = useState<UserRole>('staff');
  const [saving, setSaving] = useState(false);

  const load = async () => {
    setLoading(true);
    setError('');
    try {
      const items = await fetchAdminUsers();
      setUsers(items);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load team members');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void load();
  }, []);

  const changeRole = async (userId: string, nextRole: UserRole) => {
    try {
      const updated = await updateAdminUserRole(userId, nextRole);
      setUsers((prev) => prev.map((u) => (u.id === userId ? updated : u)));
      pushToast({ variant: 'success', title: 'Role saved in Firestore', description: `Assigned ${nextRole}` });
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Update failed',
        description: err instanceof Error ? err.message : 'Unable to update role',
      });
    }
  };

  const handleInvite = async (e: FormEvent) => {
    e.preventDefault();
    if (!name.trim() || !email.trim()) return;
    setSaving(true);
    try {
      const created = await createAdminUser({
        name: name.trim(),
        email: email.trim().toLowerCase(),
        role,
        password,
      });
      setUsers((prev) => [created, ...prev]);
      pushToast({ variant: 'success', title: 'Admin account created', description: created.email });
      setName('');
      setEmail('');
      setPassword('');
      setRole('staff');
      setInviteOpen(false);
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Create failed',
        description: err instanceof Error ? err.message : 'Unable to create admin user',
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <div style={{ display: 'grid', gap: 20 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 12 }}>
        <div>
          <h1 className="page-title">Team &amp; Role Access (RBAC)</h1>
          <p className="page-subtitle">
            Live Firestore admin_users collection — protected by RoleGuard
          </p>
        </div>
        <button type="button" className="btn btn-primary" onClick={() => setInviteOpen(true)}>
          <UserPlus size={16} />
          Add Admin User
        </button>
      </div>

      {loading ? (
        <TableSkeleton rows={4} />
      ) : error ? (
        <ErrorState message={error} onRetry={() => void load()} />
      ) : (
        <div className="table-wrapper">
          <table className="data-table">
            <thead>
              <tr>
                <th>Member</th>
                <th>Email</th>
                <th>Role</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {users.map((member) => (
                <tr key={member.id}>
                  <td>
                    <div style={{ fontWeight: 600 }}>
                      {member.name}{' '}
                      {member.id === currentUser?.id && (
                        <span className="badge badge-accent" style={{ marginLeft: 6 }}>
                          You
                        </span>
                      )}
                    </div>
                  </td>
                  <td style={{ color: 'var(--text-secondary)' }}>{member.email}</td>
                  <td>
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}>
                      <Shield size={14} style={{ color: 'var(--accent-primary)' }} />
                      <select
                        className="select"
                        style={{ minHeight: 34, padding: '4px 10px', width: 'auto' }}
                        value={member.role}
                        disabled={member.id === currentUser?.id || currentUser?.role !== 'super_admin'}
                        onChange={(e) => void changeRole(member.id, e.target.value as UserRole)}
                        aria-label={`Role for ${member.name}`}
                      >
                        <option value="super_admin">Super Admin</option>
                        <option value="manager">Manager</option>
                        <option value="staff">Staff</option>
                      </select>
                    </div>
                  </td>
                  <td>
                    <span
                      className={`badge ${
                        member.status === 'active'
                          ? 'badge-success'
                          : member.status === 'invited'
                            ? 'badge-info'
                            : 'badge-error'
                      }`}
                    >
                      {member.status}
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      <Modal open={inviteOpen} title="Add Admin User" onClose={() => setInviteOpen(false)}>
        <form onSubmit={(e) => void handleInvite(e)} style={{ display: 'grid', gap: 14 }}>
          <div className="field">
            <label className="field-label">Full Name</label>
            <input
              className="input"
              value={name}
              onChange={(e) => setName(e.target.value)}
              required
            />
          </div>
          <div className="field">
            <label className="field-label">Email</label>
            <input
              type="email"
              className="input"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
            />
          </div>
          <div className="field">
            <label className="field-label">Initial Password</label>
            <input
              type="password"
              className="input"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="Min 10 chars (upper, lower, number)"
              minLength={10}
              required
            />
          </div>
          <div className="field">
            <label className="field-label">Role</label>
            <select
              className="select"
              value={role}
              onChange={(e) => setRole(e.target.value as UserRole)}
              disabled={currentUser?.role !== 'super_admin'}
            >
              <option value="staff">Staff (Orders &amp; Menu)</option>
              {currentUser?.role === 'super_admin' && (
                <>
                  <option value="manager">Manager (Operations + Team)</option>
                  <option value="super_admin">Super Admin (Full System)</option>
                </>
              )}
            </select>
          </div>
          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
            <button type="button" className="btn btn-secondary" onClick={() => setInviteOpen(false)}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={saving}>
              {saving ? 'Creating...' : 'Create User'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
