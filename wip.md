# WIP — Render & `app.washnlaundry.com` Investigation (2026-12-16)

## Summary

Investigation of the Render backend services for `washnlaundry` (`washnlaundry-backend` on `main` and `washnlaundry-backend-dev` on `develop`).

---

## 1. `app.washnlaundry.com` Prod Logs: Repeated `404` (`36` bytes) & `401` (`47` bytes)

**Observed in Render logs (`srv-db2vbevavr4c7398iai0`, `16:39:36–16:39:50 UTC` / `22:09 IST`):**
- All 13 tenant-scoped CRM endpoints (`/api/orders/`, `/api/categories/`, `/api/items/?include_inactive=true`, `/api/customers/`, `/api/staff/`, `/api/expenses/`, `/api/credits/`, `/api/attendance/`, `/api/service-areas/`, `/api/time-slots/?kind=PICKUP`, `/api/time-slots/?kind=DELIVERY`, `/api/dashboard/stats/`, `/api/meta/`, `/api/credit-categories/`) returned **`404` (`36` bytes)**.
  - Exact body (`36` bytes): `{"detail": "Tenant shop not found."}` from `TenantMiddleware` (`crm/backend/api/middleware.py`).
- `GET /api/shops/` returned **`401` (`47` bytes)**.
  - `/api/shops/` is in `TenantMiddleware.TENANTLESS_PREFIXES`, so it bypassed the tenant check and hit `GoogleTokenAuthentication.authenticate()` (`crm/backend/api/auth.py`).
  - Exact body (`47` bytes): `{"detail":"Invalid or expired Google sign-in."}` (meaning a `Bearer` token was sent, and `verified_email()` returned `None`).

### Root Cause
1. Demo Mode sandboxes (`demo-<hex>`) and `demo.<token>` expire after `DEMO_TTL = timedelta(hours=3)` and are deleted by `purge_expired_demos()` (`crm/backend/api/demo.py`).
2. When `app.washnlaundry.com` is reopened/reloaded after the 3-hour TTL:
   - `AuthProvider._init()` (`crm/washnlaundrycrm/lib/providers/auth_provider.dart`) restores `is_demo = true`, `app_token = "demo...."`, and `demo_shop = "demo-<hex>"` from `SharedPreferences`, and sets `_role = 'owner'`.
   - `AuthProvider.refreshRole()` returns immediately when `_isDemo` is `true` **without calling `GET /api/me/`** to verify the token or shop is still valid.
   - `main.dart` sets `appProvider.setActiveTenant(authProvider.demoShopSlug)` and calls `AppProvider.loadDataFromBackend()`, firing all 15 API requests with the deleted `demo-<hex>` `X-Tenant-ID` and expired `demo.*` token.
   - `AuthProvider._refreshToken()` returns `false` when `_isDemo` is `true`, and neither `401` on `/api/shops/` nor `404` on tenant-scoped endpoints triggers `signOut()`. Every page reload repeats the same `404`/`401` failure burst until the user manually clicks **Sign out** or clears browser storage.

### Proposed Fix
- Update `AuthProvider.refreshRole()` (`crm/washnlaundrycrm/lib/providers/auth_provider.dart`) so Demo Mode sessions also verify against `GET /api/me/` on restore/init instead of returning early. When the demo token is expired/purged (`401`), `signOut()` runs (already handled for `_appToken != null`) so the user returns cleanly to `/login` (or starts a fresh sandbox).
- Add a unit/widget test covering expired Demo Mode session restore.

---

## 2. Other Render Findings

### Prod (`washnlaundry-backend` — `srv-db2vbevavr4c7398iai0`, branch `main`)
- Service is `live` (last deploy `dep-db9rbgrm8hqs73aq2dag`, `2026-10-17`, commit `db8511e`).
- Live test via `app.washnlaundry.com` in Chrome: `POST /api/demo/start/` (`201`) and `/api/*` (`200`) work once a fresh demo session is started.
- **Free-tier sleep:** Spins down after 15 min idle (`SIGTERM` observed at `15:00`, `15:30`, `16:00`, `16:57`, `17:30 UTC`); cold start takes ~25–30s (`migrate` + Gunicorn).
- **Customer Portal mismatch:** `https://customer.washnlaundry.com/` targets `https://washnlaundry-backend.onrender.com/api`, but `main` does not yet have the customer portal endpoints from `develop` / `feat/kan-214-customer-portal` (`GET /api/customer/shops/` returns `404 Not Found` on prod).
- **`/api/health/`:** No `/api/health/` route exists in `crm/backend/api/urls.py` and it is not in `TENANTLESS_PREFIXES`, so `GET /api/health/` returns `400 {"detail": "No shop selected. Send the X-Tenant-ID header."}`.

### Dev (`washnlaundry-backend-dev` — `srv-db9n0r3ncjis739ukkvg`, branch `develop`)
- Service is `live` (last deploy `dep-dbe632k9v7es73c5orv0`, `2026-10-24`, commit `2b18ad3`).
- **Cold-start timeouts (~2m 13s):** `DJANGO_DATABASE_URL` is unset in `render.yaml` (ephemeral SQLite), and `startCommand` runs `python manage.py migrate --noinput && python seed_db.py && gunicorn ...` on every wake.
  - Observed wake timeline: `17:58:23` initial request → `17:59:35` migrations finished → `18:00:26` `seed_db.py` finished → `18:00:36` Gunicorn bound port `10000`. Clients with 20s/60s timeouts fail during cold start.
- **Empty customer shop list:** Once awake, `GET /api/customer/shops/` returns `200 OK` with `{"shops": []}` because `seed_db.py` leaves `accepts_online_customers=False` by default.
