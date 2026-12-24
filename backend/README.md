# TVE Enterprise CRM — Backend (NestJS + PostgreSQL + Prisma + Redis)

Implements **Phase 2 & 3**:
- **Auth & Employee Directory** (`/api/v1/auth/login`, `/auth/me`, `/auth/employees`)
- **Leads API** (`/api/v1/leads`) — multi-tenant (`org_id`), RBAC + `assignedToId` scoping for Field Sales
- **Calling API** (`/api/v1/calling/logs`, `/calling/webhook` with HMAC SHA-256 verification)
- **Tasks API** (`/api/v1/tasks`) — full details, company-wide employee assignment, status + completion remarks, comments & audit logs

## Quick Start
```bash
cp .env.example .env
docker compose up -d
npm install
npx prisma generate
npx prisma migrate dev --name init
npm run start:dev
```

- API Base: `http://localhost:4000/api/v1`
- Swagger UI: `http://localhost:4000/api/docs`
