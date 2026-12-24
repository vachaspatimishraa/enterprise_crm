import { UserRole } from '@prisma/client';

export interface AuthUser {
  sub: string;
  orgId: string;
  userId: string;
  email: string;
  fullName: string;
  role: UserRole;
  department: string;
  modules: string[];
  permissions: string[];
}

export const ADMIN_ROLES: UserRole[] = [
  UserRole.SUPER_ADMIN,
  UserRole.ADMIN,
  UserRole.MANAGER,
];

export const USER_ADMIN_ROLES: UserRole[] = [
  UserRole.SUPER_ADMIN,
  UserRole.ADMIN,
];

export function isPrivilegedRole(role: UserRole): boolean {
  return ADMIN_ROLES.includes(role);
}

export function isAdminRole(role: UserRole): boolean {
  return USER_ADMIN_ROLES.includes(role);
}
