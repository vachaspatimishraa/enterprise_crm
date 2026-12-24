import { PrismaClient, UserRole } from '@prisma/client';
import * as bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function main() {
  const orgSlug = process.env.DEFAULT_ORG_SLUG || 'tve';
  const orgName = process.env.DEFAULT_ORG_NAME || 'TVE Enterprise';
  const adminEmail = (process.env.SEED_ADMIN_EMAIL || 'admin@tvecrm.com').toLowerCase();
  const adminUserId = (process.env.SEED_ADMIN_USER_ID || 'admin').toLowerCase();
  const adminPassword = process.env.SEED_ADMIN_PASSWORD;

  if (!adminPassword || adminPassword.length < 8) {
    throw new Error(
      'Set SEED_ADMIN_PASSWORD (min 8 chars) before running prisma/seed.ts so no weak password is used in production.',
    );
  }

  const org = await prisma.organization.upsert({
    where: { slug: orgSlug },
    update: { name: orgName, isActive: true },
    create: { slug: orgSlug, name: orgName, isActive: true },
  });

  const passwordHash = await bcrypt.hash(adminPassword, 12);
  const admin = await prisma.user.upsert({
    where: { orgId_email: { orgId: org.id, email: adminEmail } },
    update: { role: UserRole.SUPER_ADMIN, isActive: true },
    create: {
      orgId: org.id,
      userId: adminUserId,
      email: adminEmail,
      fullName: process.env.SEED_ADMIN_NAME || 'Super Admin',
      department: 'Administration',
      role: UserRole.SUPER_ADMIN,
      modules: [
        'leadManagement',
        'calling',
        'inventory',
        'dispatch',
        'purchase',
        'hrPayroll',
        'approvalsNotifications',
        'vendorManagement',
      ],
      permissions: [],
      passwordHash,
      mustChangePassword: true,
      isActive: true,
    },
  });

  console.log(`Seeded organization "${org.slug}" and Super Admin "${admin.email}" (userId: "${admin.userId}").`);
}

main()
  .catch((err) => {
    console.error(err);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
