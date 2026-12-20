# Mechanic Shop Management System

![Python](https://img.shields.io/badge/Python-3776AB?logo=python&logoColor=white&style=flat-square)
![Flask](https://img.shields.io/badge/Flask-000000?logo=flask&logoColor=white&style=flat-square)
![SQLAlchemy](https://img.shields.io/badge/SQLAlchemy-D71F00?logoColor=white&style=flat-square)
![Marshmallow](https://img.shields.io/badge/Marshmallow-black?logoColor=white&style=flat-square)
![MySQL](https://img.shields.io/badge/MySQL-4479A1?logo=mysql&logoColor=white&style=flat-square)
![JWT](https://img.shields.io/badge/JWT-black?logo=jsonwebtokens&logoColor=white&style=flat-square)
![Faker](https://img.shields.io/badge/Faker-FF6E42?style=flat-square)
![pytest](https://img.shields.io/badge/pytest-0A9EDC?logo=pytest&logoColor=white&style=flat-square)
![Postman](https://img.shields.io/badge/Postman-FF6C37?logo=postman&logoColor=white&style=flat-square)
![Swagger](https://img.shields.io/badge/Swagger-85EA2D?logo=swagger&logoColor=black&style=flat-square)
![Pylint](https://img.shields.io/badge/Pylint-enabled-brightgreen?style=flat-square)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-2088FF?logo=githubactions&logoColor=white&style=flat-square)
![Docker](https://img.shields.io/badge/Docker-2496ED?logo=docker&logoColor=white&style=flat-square)
![Kubernetes](https://img.shields.io/badge/Kubernetes-326CE5?logo=kubernetes&logoColor=white&style=flat-square)

A Flask + SQLAlchemy + MySQL backend for a mechanic shop, with role-based JWT authentication (customer, mechanic, manager), a real service-ticket lifecycle (status, cost, and parts), a stock-aware inventory system, a Faker-driven seed script, and full interactive Swagger documentation — built on the Application Factory pattern, and runnable locally in Docker containers or on a Kubernetes cluster alongside a PostgreSQL database. Built for the "Database Design and Planning with ERDs," "SQLAlchemy Relationships," "Marshmallow Schemas & CRUD Endpoints," "Application Factory Pattern," "Rate Limiting and Caching," "Token Authentication," "Advanced SQLAlchemy Queries," "Implementing Junction Tables with Additional Fields," and "API Documentation" course modules.

**Author:** Kathy Booth (with contributions from Claude and GitHub Copilot)

---

## Table of Contents

- [Changelog](#changelog)
- [Tech Stack](#tech-stack)
- [Getting Started](#getting-started)
- [Run with Docker](#run-with-docker)
- [Run on Kubernetes](#run-on-kubernetes)
- [Database Setup](#database-setup)
- [Seed Data](#seed-data)
- [Entity-Relationship Diagram](#entity-relationship-diagram)
- [Roles & Authorization](#roles--authorization)
- [API Endpoints](#api-endpoints)
- [Interactive Documentation (Swagger)](#interactive-documentation-swagger)
- [Authentication](#authentication)
- [Rate Limiting & Caching](#rate-limiting--caching)
- [Pagination](#pagination)
- [Inventory & Stock Tracking](#inventory--stock-tracking)
- [Error Handling](#error-handling)
- [Project Structure](#project-structure)
- [Architecture Notes](#architecture-notes)
- [Testing](#testing)
- [CI/CD](#cicd)
- [Deployment](#deployment)
- [Future Extensions](#future-extensions)

---

## Changelog

### 2026-12-18: Kubernetes Deployment (Local Cluster)

The API now also runs on a local Kubernetes cluster (Docker Desktop, kubeadm, single node), using the same image Docker Compose builds. See [Run on Kubernetes](#run-on-kubernetes).

- Added a `k8s/` folder with three manifests: `secret.yaml` (local practice credentials), `db.yaml` (PostgreSQL with a PersistentVolumeClaim, a Deployment, and a Service), and `api.yaml` (the API as a 2-replica Deployment behind a LoadBalancer Service on port 8000).
- The API's readiness and liveness probes both use `GET /health`. Because `/health` never touches the database (see 2026-11-23), a slow or restarting database can't cause Kubernetes to restart healthy API pods.
- Verified by hand: tables created inside the cluster, a pod deleted on purpose and replaced automatically by the Deployment, and the Deployment scaled from 2 to 4 replicas and back.
- Running more than one replica exposed a known limitation in practice: Flask-Limiter and Flask-Caching use in-memory stores, so each pod keeps its own separate rate-limit counts and cache. See [Future Extensions](#future-extensions).
- No application code changed.

### 2026-12-18: Docker Setup for Local Development

The API can now run in Docker containers, alongside its own PostgreSQL database, with one command. See [Run with Docker](#run-with-docker).

- Added a `Dockerfile` that builds the API on the official `python:3.12-slim` image and starts it with Gunicorn (`gunicorn flask_app:app`), the same way Render runs it. Python 3.12 rather than 3.14, since it's the more widely supported version for libraries like `psycopg2`.
- Added `docker-compose.yml`, which starts two containers together: the API, and a `postgres:16` database standing in for Neon. A health check on the database container makes the API wait until PostgreSQL is ready to accept connections, instead of starting too early and failing. A named volume keeps the database's data between restarts.
- Added `.dockerignore`, so the local virtual environment, `.env`, Git history, and test caches are never copied into the image.
- **Fixed a Swagger issue found while testing the container:** `swagger.yaml` hardcoded `host: "mechanic-project.onrender.com"`, so the docs served from `localhost` still sent every "Try it out" request to the live Render API, and the browser blocked it as a cross-origin (CORS) request ("Failed to fetch"). Removed `host` and `schemes` entirely: with neither set, Swagger UI sends requests to whichever server is serving the docs, so the same file now works on Render and locally without any change between them.
- No application code changed, and both test suites are unaffected (pytest **201**, unittest **62**).

### 2026-11-23: Health Check Made Database-Free

The free Neon plan includes a monthly compute allowance. UptimeRobot polls `GET /health` every 5 minutes, and the endpoint ran a `SELECT 1` each time, which kept the database awake around the clock and used up the allowance before the month ended.

- `GET /health` now only reports that the web process is up and never queries the database, so the database can sleep between real requests.
- The previous connectivity check moved to `GET /health/db`, which is meant to be called by hand rather than by a frequent monitor.
- `tests/test_health.py` grew from 2 to 4 tests, including one proving `/health` never touches the database. Both routes are documented in `swagger.yaml`. Suite total: pytest **201**, unittest suite unaffected at **62**.

### 2026-11-09: Production Database Moved to Neon

Render's free Postgres database expires after a set period, so the production database moved to [Neon](https://neon.com), whose free plan doesn't expire. Only the database moved -- the web service is still on Render.

- Dumped the Render database with `pg_dump --no-owner --no-acl` and restored it into a new Neon project with `psql -f`, then compared row counts table by table. Then pointed Render's `SQLALCHEMY_DATABASE_URI` environment variable at Neon's connection string. The switch itself needed no code change, since `ProductionConfig` already read the URI from the environment.
- Added `SQLALCHEMY_ENGINE_OPTIONS = {"pool_pre_ping": True}` to `ProductionConfig`. Neon suspends a database after 5 minutes idle and drops its connections, so without pre-ping the first request after a quiet stretch can grab a dead pooled connection and fail. Pre-ping tests each connection before using it and swaps in a fresh one if it's dead. See [Deployment](#deployment).
- `*.sql` added to `.gitignore`, so database dumps (which hold real rows) can never get committed by accident.
- `tests/test_config.py` added (1 test) confirming pre-ping stays on in production. Suite total: pytest **199**.

### 2026-10-21: Monitoring Live

`GET /health` is now actively polled by [UptimeRobot](https://uptimerobot.com) every 5 minutes, with email alerts on failure, closing the loop on the monitoring work below -- the endpoint existed and was tested before, but nothing was actually watching it yet. See [Monitoring](#monitoring) for the status page link and a note on free-tier cold-start behavior.

### 2026-10-21: DRY Cleanup (Uniqueness Checks, 404 Responses)

A second-pass code review (GitHub Copilot) confirmed the monitoring/CI/CD changes below were correctly incorporated, and flagged two small repetition patterns as optional cleanup -- not required fixes, but addressed here anyway:

- **Duplicate-value checks:** `customer_service.email_taken`, `mechanic_service.email_taken`, and `inventory_service.name_taken` were three copies of the same query shape (select the model, filter one column, optionally exclude a row by id, return whether anything matched). Factored into one shared `app/services/uniqueness.py:value_taken()`; all three functions keep their original name, signature, and docstring, now as thin wrappers around the shared implementation.
- **Repeated 404 responses:** `jsonify({"error": "<X> not found."}), 404` appeared 17 times across all four blueprints' route files. Added `not_found_response()` to `app/utils/errors.py` (alongside the existing `validation_error_response()`), and replaced every call site with it, including the two cases that build a parameterized message (e.g. `"Mechanic id 7 not found."`).
- No behavior changed: same response shapes, same status codes, same messages. Full suite (198 pytest + 62 unittest) and Pylint re-verified after the refactor.

### 2026-10-21: Monitoring, Coverage Gate, and Automated Rollback

Addresses grading feedback on the "API Deployment and CI/CD Pipeline" assignment: both Deployment and CI/CD Pipeline scored "Proficient" (80%), with specific suggestions for reaching "Exemplary" (monitoring/alerting on deployment, additional pipeline stages, clearer documentation). All three are addressed below.

- **Monitoring:** Added `GET /health` (`app/blueprints/health/`), an unauthenticated, rate-limit-exempt endpoint that checks real database connectivity (not just "the process is running") and returns 200/`{"status": "ok"}` or 503 with an error detail. Meant to be polled every few minutes by an external uptime monitor (e.g. UptimeRobot, Better Uptime), which alerts the moment the live site stops responding -- catching an outage between deploys, which neither CI nor the `deploy` job's own success/failure can see.
- **Structured logging:** Added `app/logging_config.py`. Every request now logs one INFO line (`METHOD path -> status (duration)`) tagged with a short correlation ID, and that same ID is echoed back as an `X-Request-ID` response header -- so a bug report ("my request failed") can be matched to the exact server-side log line, including any traceback the existing unhandled-exception handler (`error_handlers.py`) logs. Render's own Logs tab is where these are read in practice; see [Monitoring](#monitoring).
- **CI/CD pipeline, two new gates:**
  - Coverage is now measured and enforced in the same step as the pytest suite (`--cov=app --cov-fail-under=90`), with the report uploaded as a build artifact. Threshold set a few points under this suite's actual ~97%, so it still catches a real regression (e.g. a new blueprint shipped with no tests) without failing CI over routine day-to-day coverage fluctuation.
  - A new `rollback` job runs only if `deploy` itself fails (`needs: deploy`, gated on `needs.deploy.result == 'failure'`): it queries Render's API for the most recent deploy still marked `live`, then calls Render's rollback endpoint to restore it automatically, without needing to notice the failure and roll back by hand first.
- Linting (Pylint) was already a pipeline stage before this round of changes -- not newly added, despite being one of the feedback's example suggestions.
- `tests/test_health.py` added (2 tests: healthy-database and simulated-outage cases) for the new endpoint. Suite totals: pytest **198** (196 + 2 new), unittest suite unaffected at **62**.

### 2026-10-11: Live Deployment on Render, Full CI/CD Pipeline

- The API is now deployed and publicly reachable, running on [Render](https://render.com), backed by a managed Postgres database (also hosted on Render at the time; since moved to Neon -- see 2026-11-09) instead of the local MySQL used in development. See [Deployment](#deployment) for the live URL and how the deployment is configured.
- Added `flask_app.py`, a dedicated production entry point for gunicorn (`gunicorn flask_app:app`) -- deliberately kept separate from `run.py`, which still runs local development exactly as before (Flask's own dev server, `DevelopmentConfig`, real MySQL). Nothing about local development changed.
- Added `ProductionConfig` to `config.py`: `DEBUG = False`, and a database URI read from the `SQLALCHEMY_DATABASE_URI` environment variable with its scheme rewritten to `postgresql+psycopg2://` -- SQLAlchemy 2.0+ otherwise defaults a bare `postgresql://` URL to psycopg3 (an entirely different, unrelated package also named `psycopg`), which this project does not install. This was a real, non-obvious failure encountered live during deployment, not a precaution taken in advance.
- `psycopg2-binary` used instead of plain `psycopg2`: the non-binary package requires compiling against system PostgreSQL libraries at install time, which isn't reliably available in Render's build environment; `-binary` ships precompiled and installs cleanly there. (The lesson material itself flags this exact Mac-vs-deployment distinction; the same reasoning applies to Render's Linux build environment.)
- Every dependency in `requirements.txt` is now version-pinned (previously unpinned except for the two deployment additions), generated from a known-good, fully-tested local environment -- an unpinned install on Render could otherwise silently pull a newer, untested version of any package at build time.
- `app/static/swagger.yaml`'s `host` and `schemes` updated from `127.0.0.1:5000`/`http` to the live Render domain/`https`, so the hosted `/api/docs` page reflects the real, reachable API rather than localhost.
- `.github/workflows/ci_cd.yml` gained a `deploy` job, dependent on the existing `test` job (`needs: test`) -- a push to `main` now only triggers a real deployment if the full test suite (pytest, unittest) and Pylint all pass first. Render's own Auto-Deploy setting was turned off specifically so this GitHub Actions job is the only path to production, rather than Render redeploying independently on every push regardless of test outcome.
- Render also offers a built-in "After CI Checks Pass" auto-deploy option that would have accomplished the same test-gated-deploy outcome with no separate job or secrets required. The explicit GitHub Actions `deploy` job was used instead: the assignment requires it by name, and the checkout → build → test → gated-deploy shape is the general CI/CD pattern that transfers to any hosting provider, not a Render-specific shortcut.

### 2026-10-09: CI Now Runs Both Test Suites

- `.github/workflows/ci_cd.yml` gained a dedicated step running the `unittest` suite (`python -m unittest discover tests`), alongside the existing pytest and Pylint steps. Previously, CI only ran pytest -- since the `unittest` suite is deliberately excluded from pytest's own collection (`conftest.py`'s `collect_ignore`, added to prevent double-counting), it was never actually being verified by CI at all, even though it's a real, maintained part of this project.
- The workflow's own header comment updated to reflect that it's no longer just a carried-over habit: a later lesson ("Intro to CI/CD and GitHub Actions") made a CI pipeline an explicit assignment requirement, and this existing workflow was extended to meet it rather than being rebuilt.
- See [CI](#ci) for what the workflow now runs.

### 2026-10-08: Direct Unit Tests for the Service Layer

- Added `tests/test_services.py` (23 tests), calling every function across all four `app/services/` modules directly -- no Flask request, no HTTP client, no authentication. This is the concrete benefit a service layer is supposed to provide: a business rule (duplicate-email exclusion on update, stock over-allocation, the self-exclusion logic on name/email checks, account anonymization) can be tested in isolation, without standing up a whole fake request just to reach it. Every rule here was already exercised indirectly through the route-level tests; these tests prove the rule is correct at its source.
- `seed_customer_mechanic_ticket()` added to `conftest.py`, factoring out a Customer+Mechanic+ServiceTicket setup block that both this file and `test_service_mechanics.py` needed -- removes a duplicate-code warning Pylint correctly flagged once both existed.
- Pytest total: **196** (173 + 23 new). The separate `unittest` suite (62 tests) is unaffected and still excluded from pytest's own collection via `conftest.py`'s `collect_ignore`.

### 2026-10-07: Service Layer (business logic extracted from routes)

- Added `app/services/` -- one module per resource (`customer_service.py`, `mechanic_service.py`, `service_ticket_service.py`, `inventory_service.py`) holding the actual business rules that were previously written inline inside route functions: duplicate-email/name checks, the customer service-history delete policy, account anonymization, mechanic-assignment checks, stock allocation with price-snapshotting, and bulk-mechanic-id resolution.
- Every blueprint's routes now call into this layer rather than embedding the logic directly -- a route's job is now limited to parsing the request, calling the right service function(s), and shaping the response, with the actual decision ("is this email taken," "can this part be allocated," "may this customer close their account") living in exactly one place per rule.
- No behavior changed: every status code, error message, and response shape is identical to before this refactor. All 173 pytest tests and 62 unittest tests pass unchanged, confirming the extraction was mechanical, not a rewrite of what the API actually does.
- Taken in response to code-review feedback suggesting a service-layer or repository-pattern refactor as a next step beyond "working API." Service layer (not repository) was chosen specifically because the routes' complexity was in business rules, not in database query construction -- most queries already went through the shared `paginate_query()` helper or a plain `db.session.get()`, so a repository layer would have had little left to abstract.

### 2026-10-05: Second Test Suite (unittest, one file per blueprint)

- Added a second, `unittest`-based test suite under `tests/unittest_suite/` (`test_customers.py`, `test_mechanics.py`, `test_service_tickets.py`, `test_inventory.py`), satisfying a later assignment's literal requirement: `unittest` specifically (not `pytest`), one file per blueprint, at least one test per route, run via `python -m unittest discover tests`. The existing pytest suite remains the primary, exhaustive suite -- this one exists alongside it, not instead of it.
- The new suite lives in its own subfolder with its own `__init__.py` (required for `unittest discover` to find it), specifically so that `pytest` -- which automatically collects `unittest.TestCase` classes too -- doesn't silently double-count both suites together when run normally. `conftest.py` declares `collect_ignore = ["unittest_suite"]` to exclude it from pytest's own collection.
- Both suites reuse the same plain-function helpers already in `conftest.py` rather than duplicating setup logic in a second style.
- See [Testing](#testing) for how to run each suite and why both exist.

### 2026-09-30: Interactive Swagger Documentation

- Added full OpenAPI/Swagger 2.0 documentation (`app/static/swagger.yaml`), served interactively at `/api/docs` via `flask-swagger-ui`. Covers all 31 operations across all four resources (Customer, Mechanic, Service Ticket, Inventory) -- every request body, response shape, and status code, including error cases (401/403/404/409/429) with real example messages, not just the happy path.
- Two named security schemes (`customerAuth`, `mechanicAuth`) reflect the API's actual two-token-type auth model, rather than a single generic scheme -- a meaningful departure from the lesson's own simpler example, made because this API genuinely has two non-interchangeable token types.
- Every documented response was verified against the live running server and real seeded data (including the trickier cases: the over-allocation message on `add-part`, both soft-delete and hard-delete 409/403 paths, and role-based 403s), not written from reading the route code alone.
- `persistAuthorization: true` added to the Swagger UI config so an authorized token survives a page reload (needed constantly while iterating on the spec itself).
- See [Interactive Documentation (Swagger)](#interactive-documentation-swagger) for how to use it.

### 2026-09-29: Code Review Pass -- Cache Key Correction and a Database-Level Uniqueness Constraint

A code review (using GitHub Copilot's review feature) surfaced one real, previously-unnoticed bug and one worthwhile hardening suggestion. See [Future Extensions](#future-extensions) for the rest of the review's out-of-scope-for-now suggestions, recorded there rather than acted on.

- **Fixed a real caching bug: `GET /mechanics?page=1` and `?page=2` were sharing one cache entry.** `@cache.cached(timeout=60, key_prefix=MECHANICS_CACHE_KEY)` used a fixed string as its cache key, which does **not** automatically vary by query string -- Flask-Caching requires `query_string=True` for that. This README previously stated (incorrectly) that "each page/page_size combination is cached under its own key"; that was never true until this fix. Whichever page was requested first was the page every subsequent request saw, regardless of what `?page=` actually asked for, until the cache expired or was cleared. Fixed by switching to `@cache.cached(timeout=60, query_string=True)`.
- **Added a composite primary key to the `service_mechanics` junction table** (`ticket_id` + `mechanic_id`). Duplicate-assignment protection previously lived only at the application level (`assign_mechanic` checking `if mechanic in ticket.mechanics` before appending) -- which has a real, if narrow, race-condition gap: two near-simultaneous requests could both pass that check before either commits. The composite primary key makes the database itself refuse a second row for the same pair, regardless of what the application layer does or doesn't catch. This is consistent with the ERD-fidelity correction already made elsewhere in this project (see [Architecture Notes](#architecture-notes)): the lesson's own example doesn't mark either junction-table column as a primary key, but nothing in the assignment actually requires matching that.
- 2 new tests: one confirming pages are now cached separately, one confirming the database rejects a duplicate junction row even when the ORM's own duplicate check is bypassed entirely.

### 2026-09-28: Inventory Resource, Stock Tracking, and Consistent Pagination

- Added a new `Inventory` resource (`/inventory`): parts catalog with `name`, `price`, and `quantity_on_hand`. Full CRUD, manager-only for writes, readable by any logged-in mechanic. A part that has been used on any ticket cannot be deleted (`409`) -- same "history stays" reasoning as ticket records.
- Added `PUT /service-tickets/<id>/add-part/<inventory_id>` (bulk-add-a-part). Open to a manager or a mechanic assigned to that specific ticket. Copies the part's current price onto the ticket line (`unit_price`) so a later price change never rewrites a past ticket's cost, and **decrements `Inventory.quantity_on_hand`** by whatever is actually allocated -- refusing the request with a `400` (naming how many are actually available) if it would over-allocate past what's in stock.
- The junction between `ServiceTicket` and `Inventory` is a full model (`TicketPart`), not a bare `db.Table` -- this is the optional challenge from the "Junction Tables with Additional Fields" lesson, since a ticket needs to record _how many_ of a part it used and at _what price_, not just that a link exists.
- **`PUT /service-tickets/<id>/status` now requires the calling mechanic to actually be assigned to that ticket** (a manager may still update any ticket's status). Previously any logged-in mechanic could change the status of a ticket they had no connection to -- closing that gap.
- **Consistent pagination added to every remaining list route**: `GET /mechanics`, `GET /service-tickets`, `GET /service-tickets/my-tickets`, and `GET /inventory` (joining `GET /customers` and `GET /customers/my-tickets`, already paginated). All four share one `paginate_query()` helper (`app/utils/pagination.py`) rather than four near-duplicate implementations of the same offset/limit/count logic.
- `GET /mechanics`'s cache invalidation switched from deleting one key to `cache.clear()`: since each `page`/`page_size` combination is now cached under its own key, a single-key delete could leave a stale page 2 behind after a write. This is safe specifically because `GET /mechanics` is the only cached route in the app.
- `seed.py` updated: a real parts catalog with realistic per-part stock levels (one part, Brake Rotor, deliberately seeded low so the over-allocation check has a ready-made example to demo), and seeded tickets now attach parts (decrementing stock accordingly) alongside mechanics.
- ~20 new/updated tests covering inventory CRUD, add-part (including stock decrement and over-allocation), status-update ownership, and pagination on every newly-paginated route.

### 2026-09-25: Role-Based Authorization, Ticket Lifecycle, Sorting, and Pagination

This was the largest single change to the project -- a deliberate redesign that goes well beyond the lesson's minimum requirements, aimed at making the API reflect how a real shop would actually operate rather than leaving every action open to everyone.

- **Mechanic authentication and roles.** `Mechanic` gained `password_hash` and `role` (`"mechanic"` or `"manager"`). `POST /mechanics/login` mirrors customer login. Unlike `Customer`, a mechanic account cannot self-register -- only an existing manager can create one.
- **Service ticket lifecycle.** `ServiceTicket` gained `status` (`Pending` → `In Progress` → `Completed` → `Paid` → `Picked Up`) and `cost` (the estimate given up front, editable later). Editing a ticket's description or cost, and assigning or removing mechanics (single or bulk), are manager-only.
- **`service_date` is now a real `Date` column** (was `VARCHAR`), and **`salary`/`cost` use `Decimal`, not float** -- see [Architecture Notes](#architecture-notes) for the story behind this, including a correction to an earlier, mistaken claim in this README about ERD type fidelity being a grading requirement.
- **Bulk mechanic assignment.** `PUT /service-tickets/<id>/edit` takes `add_ids`/`remove_ids` and applies both in one request, idempotently (a redundant add/remove is silently skipped; a nonexistent mechanic id is still a real `404`).
- **Salary privacy.** A regular mechanic can view their own full profile (including salary) but not anyone else's, and cannot see the full roster at all (`GET /mechanics` is manager-only, since it includes everyone's pay). The three sorting/insight endpoints are open to any mechanic but never include salary in their response.
- **Sorting/insight endpoints**, all mechanic-authenticated, all supporting `?order=asc` to reverse the default descending sort: `GET /mechanics/most-tickets`, `GET /mechanics/open-tickets`, `GET /mechanics/closed-tickets`.
- **Customer account deletion became a soft delete with anonymization** (`deleted_at`, scrubbed name/email/phone) rather than a hard delete -- and, after further thought, **a customer with ANY service history cannot delete their account online at all** (`409`): tickets are the shop's business records, and letting a customer scrub the identity attached to them would defeat that purpose. Only a customer with zero tickets can close their own account. A closed account's token stops working immediately (not just at its natural 1-hour expiry), and its email frees up for reuse.
- **Tokens no longer trust their own claims for authorization.** Both `token_required` and `mechanic_token_required` look up the account fresh from the database on every request; a mechanic's `role` is read from that fresh lookup, never from the token payload. This means deleting a mechanic invalidates their token immediately, and promoting/demoting a mechanic takes effect on their very next request -- not their next login.
- **`GET /customers` and `GET /customers/<id>` now require a mechanic token** (any role) -- previously public, which was inconsistent once the rest of the API required authentication and once these responses could include personal data.
- 68 new/updated tests across mechanic auth, mechanic routes, mechanic sorting, service ticket routes, customer routes, rate limiting, and caching.

### 2026-09-23: Token Authentication and Standardized Error Handling

- Added JWT-based token authentication for the `Customer` resource. `POST /customers/login` exchanges an email and password for a token; `GET /customers/my-tickets`, `PUT /customers/<id>`, and `DELETE /customers/<id>` all require a valid token, and the latter two additionally verify the token's customer matches the id in the URL.
- `Customer` gained a `password_hash` column, hashed with `werkzeug.security` and never returned in any response. Not part of the class-provided ERD -- a deliberate, necessary extension for this lesson.
- Standardized every validation-failure response across all three resources to the same `{"error": "...", "details": {...}}` envelope every other error in this API already used -- directly addressing instructor feedback asking for more comprehensive, consistent error handling.
- Added `app/utils/util.py` (`encode_token`, `token_required`) and `app/utils/errors.py` (`validation_error_response`), both shared across blueprints.
- 15 new/updated tests.

### 2026-09-22: Extended Rate Limiting and Caching Coverage

- Rate limited `DELETE /customers/<id>` and `DELETE /mechanics/<id>` to 10 requests per hour per client IP.
- Added a global default limit (`200 per day, 50 per hour`) on the `Limiter` instance itself, applying automatically to every route with no route-specific limit.
- Extended caching to `GET /mechanics/<id>` (later removed once that route also required authentication -- see [Architecture Notes](#architecture-notes)).
- 8 new tests.

### 2026-09-21: Rate Limiting and Caching

- Added Flask-Limiter, rate limiting `POST /customers` to 5 requests per hour per client IP.
- Added Flask-Caching, caching `GET /mechanics` for 60 seconds, with explicit invalidation on every write.
- Config split by environment: `DevelopmentConfig` uses `SimpleCache` and a `memory://` rate-limit store; `TestingConfig` uses `NullCache` and disables rate limiting entirely.
- 10 new tests.

### 2026-09-16: Global Error Handling, CI, and Dependency Fix

- Added global error handlers (`app/error_handlers.py`) so unmatched routes, wrong HTTP methods, and malformed/missing JSON bodies all return consistent JSON.
- Added `.github/workflows/ci_cd.yml`: runs the full test suite and Pylint on every push/PR.
- Fixed a real gap in `requirements.txt` that would have broken a fresh install with `ModuleNotFoundError`.
- 4 new tests.

### 2026-09-15: Mechanic and ServiceTicket Resources, Application Factory Refactor

- Added full CRUD for `Mechanic` and routes for `ServiceTicket` (create, get-all, get-one, assign/remove-mechanic).
- Reorganized into the Application Factory pattern's blueprint structure.
- 24 new tests.

### 2026-09-14: ERD Correction

- Rebuilt all three models and the junction table to match the class-provided ERD exactly, after an earlier draft diverged from it.

### 2026-09-14: Initial Models & Project Setup

- Set up the project as a Flask application using the app factory pattern, with separate MySQL (development) and SQLite (testing) configs.
- Built `Customer`, `Mechanic`, and `ServiceTicket` models plus the junction table.

---

## Tech Stack

| Layer                      | Technology                                                                                                    |
| -------------------------- | ------------------------------------------------------------------------------------------------------------- |
| Web framework              | Flask (Application Factory pattern)                                                                           |
| ORM                        | Flask-SQLAlchemy (SQLAlchemy 2.0 `Mapped`/`mapped_column` style)                                              |
| Serialization / validation | Flask-Marshmallow, marshmallow-sqlalchemy                                                                     |
| Database                   | MySQL (via `mysql-connector-python`) in development; PostgreSQL on Neon (via `psycopg2-binary`) in production |
| Authentication             | JWT (`python-jose`), `werkzeug.security` for password hashing, role-based access                              |
| Rate limiting              | Flask-Limiter (in-memory store)                                                                               |
| Caching                    | Flask-Caching (`SimpleCache` in development, `NullCache` in tests)                                            |
| Seed data                  | Faker                                                                                                         |
| Config / secrets           | `python-dotenv` (`.env`, gitignored)                                                                          |
| Testing                    | pytest, with an isolated in-memory SQLite database                                                            |
| Manual API testing         | Postman (collection included in the repo)                                                                     |
| API documentation          | Swagger / OpenAPI 2.0 (`flask-swagger-ui`), interactive at `/api/docs`                                        |
| Linting                    | Pylint                                                                                                        |
| Production server          | Gunicorn                                                                                                      |
| Hosting                    | Render (web service); Neon (serverless Postgres database)                                                     |
| CI/CD                      | GitHub Actions -- test + lint, then a deploy job gated on them passing                                        |
| Containers                 | Docker and Docker Compose, for running the API and a PostgreSQL database locally                              |
| Orchestration              | Kubernetes (Docker Desktop's built-in cluster), with manifests in `k8s/`                                      |

---

## Getting Started

### Prerequisites

- Python 3.x
- MySQL Workbench (or another way to run a local MySQL server)

### Installation

```powershell
git clone <repo-url>
cd Mechanic_project
python -m venv venv
venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

### Environment Variables

Create a `.env` file in the project root:

```
DB_USER=root
DB_PASSWORD=your_actual_mysql_password
DB_HOST=localhost
DB_NAME=mechanic_shop
SECRET_KEY=a_long_random_string_used_to_sign_jwts
MANAGER_EMAIL=manager@shop.com
MANAGER_PASSWORD=choose_your_own_password
```

`SECRET_KEY` signs and verifies every JWT (customer and mechanic alike). `MANAGER_EMAIL`/`MANAGER_PASSWORD` are read only by `seed.py`, to create the one manager account you'll actually want to remember the login for (see [Seed Data](#seed-data)). Treat all of these like passwords -- never commit real values.

This covers local development (`DevelopmentConfig`, real MySQL). Running or testing against the production config locally additionally requires a `SQLALCHEMY_DATABASE_URI` line in the same `.env` file (Neon's Postgres connection string) -- see [Deployment](#deployment).

### Run locally

```powershell
python run.py
```

This creates every table defined by the models (if they don't already exist) in the real MySQL database configured above, then starts the Flask dev server.

---

## Run with Docker

Docker runs the API in a container alongside its own PostgreSQL database, so nothing needs to be installed locally except Docker itself -- no Python virtual environment, no MySQL server. The container runs the same way it does in production: `ProductionConfig`, served by Gunicorn.

### Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (free for personal use). On Windows, it uses WSL 2, which the installer can set up.

### Start the API and database

From the project root:

```powershell
docker compose up --build
```

The first build takes a few minutes while Docker downloads the Python and PostgreSQL images and installs the dependencies; later builds reuse the cached layers and are much faster. The API is ready when the log shows Gunicorn's `Listening at: http://0.0.0.0:8000` line.

### Create the tables (first run only)

The Docker database starts empty. With the containers running, open a second terminal and run:

```powershell
docker compose exec api python -c "from flask_app import app; from app.extensions import db; app.app_context().push(); db.create_all(); print('Tables created')"
```

This runs inside the API container and creates every table from the models in the PostgreSQL container. `seed.py` was written for the local MySQL setup and hasn't been run against the Docker database, so the quickest way to get test data is to register a customer through Swagger.

### Try it

- Health check: [http://localhost:8000/health](http://localhost:8000/health)
- Interactive docs: [http://localhost:8000/api/docs](http://localhost:8000/api/docs)

### Stop it

Press **Ctrl + C**, then:

```powershell
docker compose down
```

Data in the Docker database is kept between runs (in the `pgdata` volume). To wipe it and start fresh, use `docker compose down -v`.

### What's in each file

- **`Dockerfile`** -- the recipe for the API image: `python:3.12-slim`, install `requirements.txt`, copy in the code, start Gunicorn on port 8000. `requirements.txt` is copied and installed before the rest of the code, so Docker can reuse that slow step on later builds unless the dependencies actually change.
- **`docker-compose.yml`** -- starts the `api` and `db` containers together, connects them, and makes the API wait for the database's health check to pass before starting.
- **`.dockerignore`** -- keeps the local virtual environment, `.env`, Git history, and test caches out of the image.

The database username, password, and `SECRET_KEY` in `docker-compose.yml` are local practice values only. The real production values stay in Render's dashboard and are never stored in the repo. Data created in Docker is completely separate from the live Neon database.

---

## Run on Kubernetes

The same API image can also run on a local Kubernetes cluster. Kubernetes runs two copies (pods) of the API, spreads requests across them, replaces a pod automatically if it crashes or is deleted, and only sends traffic to a pod once its health check passes.

### Prerequisites

- Docker Desktop, with Kubernetes turned on: open the **Kubernetes** page in Docker Desktop, click **Create cluster**, and choose **kubeadm**. kubeadm can use images already built on this machine, so the API image doesn't need to be pushed to a registry first.
- The API image built at least once with `docker compose up --build` (see [Run with Docker](#run-with-docker)). Kubernetes uses that image, `mechanic_project-api:latest`.
- Docker Compose stopped (`docker compose down`), since both setups use port 8000.

Check that the cluster is ready:

```powershell
kubectl get nodes
```

One node, `docker-desktop`, should show `Ready`.

### Deploy

```powershell
kubectl apply -f k8s/
kubectl get pods -w
```

Wait until all three pods (one `mechanic-db-...`, two `mechanic-api-...`) show `1/1` and `Running`, then press **Ctrl + C**.

### Create the tables (first deploy only)

```powershell
kubectl exec deploy/mechanic-api -- python -c "from flask_app import app; from app.extensions import db; app.app_context().push(); db.create_all(); print('Tables created')"
```

This runs inside one API pod. Both pods share the same database, so it only needs to run once.

### Try it

- Health check: [http://localhost:8000/health](http://localhost:8000/health)
- Interactive docs: [http://localhost:8000/api/docs](http://localhost:8000/api/docs)

### Self-healing and scaling

Delete one API pod on purpose (use a real name from `kubectl get pods`):

```powershell
kubectl delete pod <mechanic-api-pod-name>
kubectl get pods
```

A new pod with a different name appears within seconds, because the Deployment always keeps 2 running. It shows `0/1` until its readiness probe passes, and the other pod keeps serving requests in the meantime.

To scale up and back down:

```powershell
kubectl scale deployment mechanic-api --replicas=4
kubectl scale deployment mechanic-api --replicas=2
```

### Stop or remove it

- To pause: click **Stop** on Docker Desktop's Kubernetes page. Everything comes back when the cluster starts again.
- To remove the app from the cluster: `kubectl delete -f k8s/`. This also deletes the database's storage claim, so its data is gone.

### What's in each file

- **`k8s/secret.yaml`** -- the database credentials, connection string, and `SECRET_KEY`, stored as a Kubernetes Secret so the other files reference them instead of repeating them. These are local practice values only, not the production ones.
- **`k8s/db.yaml`** -- PostgreSQL: a PersistentVolumeClaim (1 GiB of storage that survives pod restarts), a Deployment running one `postgres:16` pod with a `pg_isready` readiness probe, and a Service that gives it the stable internal name `mechanic-db`, which the API's connection string uses.
- **`k8s/api.yaml`** -- the API: a Deployment running 2 replicas of the local image (`imagePullPolicy: Never`, so Kubernetes uses the image on this machine rather than looking for it online), with readiness and liveness probes on `GET /health`, and a LoadBalancer Service that exposes it at `localhost:8000` and spreads requests across the pods.

**Readiness vs. liveness:** the readiness probe decides whether a pod should receive traffic yet; the liveness probe decides whether a pod is stuck and should be restarted. Both use `/health`, which deliberately doesn't query the database, so a database hiccup never makes Kubernetes restart API pods that are otherwise fine.

---

## Database Setup

1. Open MySQL Workbench and connect to your local MySQL instance.
2. Run `CREATE DATABASE mechanic_shop;` (or whatever name you used for `DB_NAME` above).
3. Run `python run.py` once to create all tables, **or** run `python seed.py` to create the tables _and_ populate them with realistic demo data in one step (recommended -- see [Seed Data](#seed-data)).

---

## Seed Data

```powershell
python seed.py
```

This **drops and recreates every table**, then populates the database with:

- **1 manager** -- credentials from `.env`.
- **4 core mechanics** -- deliberately uneven ticket loads (one busy, one moderate, one light, one with zero tickets, as if freshly hired).
- **6 extra mechanics** -- never assigned to any ticket, safe to `DELETE` via the API.
- **12 core customers**, each with at least one ticket (and therefore, per the delete policy, cannot be deleted -- only updated).
- **6 extra customers** with no tickets -- safe to `DELETE`.
- **10 core inventory parts**, with realistic names, prices, and starting stock. `Brake Rotor` is deliberately seeded with only 3 in stock, so the over-allocation check on `add-part` has a ready-made example to demo without any manual setup.
- **6 extra inventory parts** -- never attached to any ticket, safe to `DELETE`.
- **33 service tickets**, spread across all five statuses, most with one or more parts attached (which decrements the relevant part's stock during seeding), and VINs generated to satisfy the same ISO-3779-style validator the API itself enforces.

**Password scheme (local demo data only, never for production):** every seeded customer's password is `customerpassword<id>`, and every seeded regular mechanic's password is `mechanicpassword<id>`, where `<id>` is that record's real database id. The manager account is the one exception, using whatever you set in `.env`.

**Emails are name-matched, not random.** Rather than Faker's independent `fake.email()` (which has no relationship to the name on the same row), each record's email is built directly from its generated name (e.g. `erin.wallace@example.com`), so it's recognizable at a glance in MySQL Workbench. Phone numbers use a fixed `555-###-####` pattern rather than Faker's default, which sometimes appends an extension or uses inconsistent international formatting.

Running `seed.py` again wipes and rebuilds from scratch -- it does not merge with or preserve anything added since the last run, including data created by hand through Postman, or a password changed via `PUT /customers/<id>`/`PUT /mechanics/<id>`. This is intentional: the predictable password scheme only holds if ids are predictable, which requires starting from an empty database every time.

---

## Entity-Relationship Diagram

Models started from the class-provided ERD, with several deliberate departures made once it was confirmed that nothing in the assignment actually requires exact type fidelity to it (see [Architecture Notes](#architecture-notes)):

- **Customer** -- `id`, `name`, `email`, `phone`, plus `password_hash` and `deleted_at` (not in the original ERD -- added for login and soft-delete)
- **Mechanic** -- `id`, `name`, `email`, `phone`, `salary` (`Decimal`, was `FLOAT`), plus `password_hash` and `role` (not in the original ERD)
- **Service_Ticket** -- `id`, `vin`, `service_date` (real `Date`, was `VARCHAR`), `service_desc`, plus a foreign key to `Customer`, plus `status` and `cost` (not in the original ERD)
- **Inventory** -- `id`, `name`, `price` (`Decimal`), `quantity_on_hand` -- not in the original ERD at all; added for this lesson's new resource
- **Service_Mechanics** (junction table, `db.Table`) -- `ticket_id` + `mechanic_id`, linking `Service_Ticket` and `Mechanic`
- **Ticket_Part** (junction **model**, not a bare table) -- `ticket_id` + `inventory_id` (composite primary key), `quantity`, `unit_price`. Modeled as a full class, per the optional challenge in the "Junction Tables with Additional Fields" lesson, specifically because a ticket needs to record how many of a part it used and at what price -- data a bare `db.Table` junction can't hold.

Relationships:

- **Customer → Service_Ticket**: one-to-many
- **Service_Ticket ↔ Mechanic**: many-to-many, via `Service_Mechanics`
- **Service_Ticket ↔ Inventory**: many-to-many, via `Ticket_Part`

---

## Roles & Authorization

Two roles exist on `Mechanic`: `"mechanic"` and `"manager"`. There is no third tier, and no concept of a software-vendor-level "admin" spanning multiple shops -- see [Future Extensions](#future-extensions).

Every route's access level was reasoned through individually, the same way rate limiting and caching were:

| Action                                                                 | Who                                                           | Why                                                                                                                                                     |
| ---------------------------------------------------------------------- | ------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Create a mechanic account                                              | Manager only                                                  | Staff accounts cannot self-register; letting any mechanic create (or promote) another would defeat the purpose of having roles.                         |
| View the full mechanic roster (with salary)                            | Manager only                                                  | Salary is sensitive; a regular mechanic has no legitimate reason to see everyone's pay.                                                                 |
| View a single mechanic's profile (with salary)                         | The mechanic themselves, or a manager                         | A mechanic can always see their own salary; only a manager can look up someone else's.                                                                  |
| Update or delete a mechanic account                                    | Manager only                                                  | Roster changes -- including salary and role -- are a management decision.                                                                               |
| Create a service ticket                                                | Manager only                                                  | Creation sets `cost` and `service_desc` up front, both otherwise manager-controlled.                                                                    |
| View tickets (list, single, or "my tickets")                           | Any logged-in mechanic                                        | Staff need visibility into the queue; "my tickets" is scoped to what that mechanic is personally assigned to.                                           |
| Edit a ticket's description/cost                                       | Manager only                                                  | Same reasoning as ticket creation.                                                                                                                      |
| Update a ticket's status                                               | A manager, or a mechanic **assigned to that specific ticket** | This is work a mechanic performs, but only on jobs they actually have -- a mechanic with no connection to a ticket has no business changing its status. |
| Assign/remove mechanics (single or bulk)                               | Manager only                                                  | Assigning staff to work is a management decision.                                                                                                       |
| Add a part to a ticket                                                 | A manager, or a mechanic **assigned to that specific ticket** | Same reasoning as status updates -- only someone actually working the job should say what it used.                                                      |
| Sorting/insight endpoints (most-tickets, open-tickets, closed-tickets) | Any logged-in mechanic                                        | Useful to everyone for gauging workload; response never includes salary.                                                                                |
| Inventory reads                                                        | Any logged-in mechanic                                        | Staff need part names, prices, and stock to do their work.                                                                                              |
| Inventory create/update/delete                                         | Manager only                                                  | Prices and stock levels are a management decision.                                                                                                      |

A customer's own authorization is unchanged: they can view their own tickets (`GET /customers/my-tickets`, read-only, status visible but not editable) and manage their own account, and nothing else. `GET /customers` and `GET /customers/<id>` require a mechanic token (any role) -- customer records contain personal data, so browsing them is staff-only, not public.

---

## API Endpoints

All request/response bodies are JSON. Routes marked 🔒 require a valid Bearer token (customer or mechanic, as noted); 👔 marks manager-only routes; 🔧 marks routes open to a manager **or** a mechanic assigned to that specific ticket. List routes marked 📄 are paginated -- see [Pagination](#pagination).

### Customer (`/customers`)

| Method    | URL                     | Purpose                                                                        |
| --------- | ----------------------- | ------------------------------------------------------------------------------ |
| POST      | `/customers`            | Create (register) a customer                                                   |
| POST      | `/customers/login`      | Log in, receive a JWT                                                          |
| GET 🔒 📄 | `/customers`            | List customers                                                                 |
| GET 🔒    | `/customers/<id>`       | Get one customer                                                               |
| GET 🔒 📄 | `/customers/my-tickets` | The logged-in customer's own tickets                                           |
| PUT 🔒    | `/customers/<id>`       | Update a customer (own account only)                                           |
| DELETE 🔒 | `/customers/<id>`       | Close a customer's account (own account, no service history only -- see below) |

### Mechanic (`/mechanics`)

| Method    | URL                         | Purpose                                              |
| --------- | --------------------------- | ---------------------------------------------------- |
| POST 👔   | `/mechanics`                | Create a mechanic                                    |
| POST      | `/mechanics/login`          | Log in, receive a JWT (carries the mechanic's role)  |
| GET 👔 📄 | `/mechanics`                | List all mechanics, including salary                 |
| GET 🔒    | `/mechanics/<id>`           | Get one mechanic -- own profile, or any if manager   |
| GET 🔒    | `/mechanics/most-tickets`   | Mechanics sorted by total tickets worked (`?order=`) |
| GET 🔒    | `/mechanics/open-tickets`   | Mechanics sorted by open ticket count (`?order=`)    |
| GET 🔒    | `/mechanics/closed-tickets` | Mechanics sorted by closed ticket count (`?order=`)  |
| PUT 👔    | `/mechanics/<id>`           | Update a mechanic                                    |
| DELETE 👔 | `/mechanics/<id>`           | Delete a mechanic                                    |

### Service Ticket (`/service-tickets`)

| Method    | URL                                                   | Purpose                                                 |
| --------- | ----------------------------------------------------- | ------------------------------------------------------- |
| POST 👔   | `/service-tickets`                                    | Create a service ticket                                 |
| GET 🔒 📄 | `/service-tickets`                                    | List all service tickets                                |
| GET 🔒 📄 | `/service-tickets/my-tickets`                         | Tickets the logged-in mechanic is assigned to           |
| GET 🔒    | `/service-tickets/<id>`                               | Get one service ticket                                  |
| PUT 👔    | `/service-tickets/<id>`                               | Update description and/or cost                          |
| PUT 🔧    | `/service-tickets/<id>/status`                        | Update status                                           |
| PUT 👔    | `/service-tickets/<id>/assign-mechanic/<mechanic_id>` | Assign one mechanic to a ticket                         |
| PUT 👔    | `/service-tickets/<id>/remove-mechanic/<mechanic_id>` | Remove one mechanic from a ticket                       |
| PUT 👔    | `/service-tickets/<id>/edit`                          | Bulk add/remove mechanics (`add_ids`/`remove_ids`)      |
| PUT 🔧    | `/service-tickets/<id>/add-part/<inventory_id>`       | Add a part to the ticket (`{"quantity": n}`, default 1) |

### Inventory (`/inventory`)

| Method    | URL               | Purpose                                                            |
| --------- | ----------------- | ------------------------------------------------------------------ |
| POST 👔   | `/inventory`      | Create a part                                                      |
| GET 🔒 📄 | `/inventory`      | List all parts                                                     |
| GET 🔒    | `/inventory/<id>` | Get one part                                                       |
| PUT 👔    | `/inventory/<id>` | Update a part's name/price/stock                                   |
| DELETE 👔 | `/inventory/<id>` | Delete a part (blocked with `409` if it's been used on any ticket) |

Deliberately no full `PUT`/`DELETE` for the ticket resource itself -- only the scoped detail/status/mechanic/part routes above -- so a completed or in-progress service record is never silently overwritten or erased wholesale.

### Health (`/health`)

| Method | URL          | Purpose                                                                      |
| ------ | ------------ | ---------------------------------------------------------------------------- |
| GET    | `/health`    | Liveness check -- 200 whenever the service is up; never touches the database |
| GET    | `/health/db` | Readiness check -- 200 if the database is reachable, else 503                |

Unauthenticated and exempt from rate limiting, by design -- see [Monitoring](#monitoring).

---

## Interactive Documentation (Swagger)

With the server running (`python run.py`), the full API is documented interactively at:

```
http://127.0.0.1:5000/api/docs
```

When running in Docker, it's at `http://localhost:8000/api/docs` instead, and on the live deployment at [mechanic-project.onrender.com/api/docs](https://mechanic-project.onrender.com/api/docs). `swagger.yaml` deliberately sets no `host`, so each copy sends its "Try it out" requests to whichever server is showing the page (see the 2026-12-18 changelog entry).

This is a Swagger UI page generated from `app/static/swagger.yaml` (OpenAPI/Swagger 2.0), covering all 31 operations across all four resources -- every request body, every response shape, and every status code the API actually returns, including the non-obvious ones (a `409` for deleting a customer with service history or a used inventory part, a `403` for a mechanic acting on a ticket they aren't assigned to, the exact `400` message `add-part` gives when a request would over-allocate a part's stock). Every documented response was verified against the real running server and real MySQL data, not just written from reading the route code.

**Two separate security schemes** are defined (`customerAuth` and `mechanicAuth`), matching the two real, non-interchangeable token types this API issues -- a customer token can never open a mechanic-only route, and vice versa. To call a protected route from the Swagger UI itself:

1. Run the relevant login route (`POST /customers/login` or `POST /mechanics/login`) directly from the page and copy the `auth_token` from the response.
2. Click **Authorize** (top right) and, under the matching scheme, type the literal word `Bearer`, a space, then the token -- e.g. `Bearer eyJhbGci...`. Swagger UI sends this value verbatim as the `Authorization` header; it does not add the `Bearer` prefix automatically.
3. Click **Authorize**, then **Close**. The token is now attached to every "Try it out" request until you log out or clear it (persisted across page reloads via `persistAuthorization: true` in the Swagger UI config).

Manager-only vs. any-mechanic vs. assigned-mechanic-only access is a distinction Swagger 2.0's `security` field can't express on its own (it can only say "a mechanicAuth token is required," not "...and specifically one with `role: manager`") -- each such route's exact requirement is spelled out in that operation's own description instead.

---

## Authentication

Two independent JWT flows exist, both signed with the same `SECRET_KEY` but distinguished by a `"type"` claim in the token payload (`"customer"` or `"mechanic"`) -- without that claim, a customer's own valid token could potentially be presented to a mechanic-only route (or vice versa) if their ids happened to collide.

### Customer flow

1. `POST /customers` registers an account with a hashed password.
2. `POST /customers/login` exchanges email/password for a token (`encode_token`).
3. `token_required` re-reads the account from the database on every request (not just the token's claims) and passes the customer's own id into the route -- a closed account's token stops working immediately, rather than remaining valid until its natural 1-hour expiry.

### Mechanic flow

1. `POST /mechanics` (manager-only) creates a mechanic account with a role and a hashed password.
2. `POST /mechanics/login` exchanges email/password for a token that also carries the mechanic's role (`encode_mechanic_token`).
3. `mechanic_token_required` re-reads the mechanic from the database on every request and passes the mechanic's id and their **current** role (read fresh, never from the token's own `role` claim) into the route. A deleted mechanic's token is rejected immediately; a promoted or demoted mechanic's access changes on their very next request, not their next login.
4. `manager_required` wraps `mechanic_token_required`, additionally checking that the (freshly looked-up) role is `"manager"`.

Both logins return the identical `401` message for a wrong password and an unregistered email, so a client can never use the response to enumerate which accounts exist.

A limited, cached, or authenticated response carries the same status codes and JSON shape described in [Error Handling](#error-handling), with these additions:

- A missing, malformed, expired, or wrong-type token returns `401` with `{"error": "..."}`.
- A structurally valid token whose account no longer exists, is inactive, has the wrong role, or belongs to the wrong owner returns `401` or `403` with `{"error": "..."}`, as appropriate.

---

## Rate Limiting & Caching

Every route decision comes down to one question: **how often is this route abused or destructive (for limiting), and how often is its data read versus written (for caching)?**

### Rate limiting

| Route                                                                          | Limit                                      | Why                                                                                                                                                              |
| ------------------------------------------------------------------------------ | ------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `POST /customers`                                                              | 5 / hour / IP                              | Creation is the write path most open to abuse. Rejected (400) attempts still count toward the limit, which is what stops probing for registered emails.          |
| `POST /mechanics`                                                              | 5 / hour / IP                              | Same reasoning, though it never touches legitimate use -- a real shop only registers a handful of mechanics total, and only a manager can even reach this route. |
| `POST /customers/login` / `POST /mechanics/login`                              | 10 / hour / IP                             | Login is a classic brute-force target. Both failed and successful attempts count toward the limit.                                                               |
| `DELETE /customers/<id>` / `DELETE /mechanics/<id>` / `DELETE /inventory/<id>` | 10 / hour / IP                             | Deletion is the most destructive route on each resource.                                                                                                         |
| Every other route                                                              | 200 / day, 50 / hour / IP (global default) | A floor applied via `default_limits` on the `Limiter` instance itself, catching every route with no limit of its own.                                            |

### Caching

| Route                                                                                 | Cached?         | Why                                                                                                                                                                                                                                                                                                                                                                                                      |
| ------------------------------------------------------------------------------------- | --------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `GET /mechanics`                                                                      | Yes, 60s        | The roster is read constantly but written to rarely. **The one cached route in the app right now.** `@cache.cached(..., query_string=True)` so each `page`/`page_size` combination gets its own cache entry (see the 2026-09-29 changelog entry for a bug this fixed); writes call `cache.clear()` rather than deleting a single key, since a targeted delete could otherwise leave a stale page behind. |
| `GET /mechanics/<id>`                                                                 | **No, removed** | Once this route required authentication, `@cache.memoize` would key each cache entry by the _requesting_ mechanic's id too -- every different requester caching their own separate copy, which `cache.delete_memoized()` could no longer reliably clear. No longer worth the complexity for now-authenticated, internal traffic.                                                                         |
| `GET /customers`, `GET /service-tickets`, `GET /inventory`, and the sorting endpoints | No              | Written to too often (customers/tickets/inventory all change constantly; the sorting endpoints depend on shop-wide ticket-assignment activity) for a timed cache to stay accurate.                                                                                                                                                                                                                       |

Authentication is always the _outer_ decorator on a cached route (`@manager_required` above `@cache.cached`), never the reverse: Flask-Caching keys its cache by the request path, not by who's asking, so if caching ran first, one authenticated request's response could be served to a later, completely unauthenticated one hitting the same path.

---

## Pagination

Every list route in the API is paginated through one shared helper, `paginate_query()` (`app/utils/pagination.py`):

```
GET /customers?page=2&page_size=10
```

- `page` defaults to `1`; invalid or missing values fall back to the default rather than erroring.
- `page_size` has a route-specific default and cap (see table below), so a client can't pull an unbounded number of rows in one call.
- A `page` past the last real page returns an **empty list**, not a `404` -- the request itself is valid, there's just nothing there.
- Results are always ordered by `id`, so pages never overlap or skip rows.

| Route                             | Default page size | Max page size | Why this default                                                                                                  |
| --------------------------------- | ----------------- | ------------- | ----------------------------------------------------------------------------------------------------------------- |
| `GET /customers`                  | 7                 | 50            | A manageable browse size for staff.                                                                               |
| `GET /customers/my-tickets`       | 2                 | 20            | Each ticket carries status, cost, mechanics, and a parts list -- heavier than it looks even a couple at a time.   |
| `GET /mechanics`                  | 5                 | 25            | A shop's roster is typically small; this is a comfortable browse size.                                            |
| `GET /service-tickets`            | 3                 | 30            | Same "each ticket is heavy" reasoning as the customer ticket list, sized slightly larger for a staff browse view. |
| `GET /service-tickets/my-tickets` | 2                 | 20            | Mirrors the customer version.                                                                                     |
| `GET /inventory`                  | 5                 | 25            | A comfortable browse size for a parts catalog.                                                                    |

Response shape (the list key name varies by resource -- `customers`, `mechanics`, `tickets`, or `inventory`):

```json
{
    "customers": [ ... ],
    "total": 14,
    "page": 1,
    "page_size": 7,
    "total_pages": 2
}
```

---

## Inventory & Stock Tracking

`Inventory` tracks the shop's parts catalog: `name`, `price`, and `quantity_on_hand`. It relates to `ServiceTicket` many-to-many through `TicketPart`, a full model (not a bare `db.Table`) that additionally records `quantity` (how many of that part were used on that specific ticket) and `unit_price` (the part's price at the moment it was added).

**Why `unit_price` is copied onto each line rather than looked up live:** if a part's catalog price changes later, every past ticket that used it would otherwise silently show a different total cost than what the customer actually agreed to. Snapshotting the price at add-time keeps historical tickets accurate regardless of later repricing.

**Stock is decremented automatically, and over-allocation is refused.** `PUT /service-tickets/<id>/add-part/<inventory_id>` checks `quantity_on_hand` before allocating: requesting more of a part than the shop has in stock returns `400` naming exactly how many are available, and nothing changes. A successful add reduces `quantity_on_hand` by the amount allocated -- so stock levels stay accurate as a side effect of normal use, rather than depending on a manager remembering to update them by hand after every job. `quantity_on_hand` can still be edited directly via `PUT /inventory/<id>` (e.g. after receiving a new shipment).

**A part used on any ticket cannot be deleted** (`409`) -- the same "history stays" principle applied to customer accounts with service history and to tickets themselves.

---

## Error Handling

Every error response in this API shares the same `{"error": "..."}` envelope, no matter which layer produces it.

- **HTTP-level errors** (404, 405, 400 malformed JSON, 415, etc.) are caught by a global handler and returned as `{"error": "..."}`.
- **Unexpected exceptions** are caught, logged server-side, and returned as a generic `{"error": "An unexpected server error occurred."}` with a 500.
- **Rate limit violations** return `429` with `{"error": "Rate limit exceeded", "detail": "..."}`.
- **Validation failures** return `400` with `{"error": "Validation failed.", "details": {...}}`, where `details` is Marshmallow's own field-by-field message dict -- built by a single shared helper, `validation_error_response()`, called from every blueprint.
- **Authentication/authorization failures** return `401` (missing/invalid/expired/wrong-type token, or an account that no longer exists/is inactive) or `403` (valid token, wrong owner or wrong role/assignment).
- **Business-rule conflicts** return `409` (deleting a customer with service history, deleting a mechanic-used part) -- the request is well-formed, but conflicts with data the system must preserve.
- **Expected application-level failures** with their own specific messages (`"Customer not found."`, `"Email already associated with an account."`, `"Not enough Brake Rotor in stock. Requested 4, only 3 available."`, etc.) are returned directly by each route.

---

## Project Structure

```
Mechanic_project/
  .env                        # local secrets, gitignored
  .gitignore                  # also ignores *.sql database dumps
  .pylintrc
  .dockerignore               # keeps venv/, .env, .git/, and caches out of the image
  Dockerfile                  # builds the API image (python:3.12-slim + Gunicorn)
  docker-compose.yml          # runs the API and a PostgreSQL container together
  k8s/                        # Kubernetes manifests (local cluster)
    secret.yaml               # local practice credentials, as a Kubernetes Secret
    db.yaml                   # PostgreSQL: storage claim, Deployment, Service
    api.yaml                  # API: 2-replica Deployment with health probes,
                              # LoadBalancer Service on port 8000
  requirements.txt
  config.py                   # DevelopmentConfig (MySQL) / TestingConfig (SQLite) /
                               # ProductionConfig (Neon Postgres, read from env vars)
  run.py                      # LOCAL entry point: builds real MySQL tables, starts
                               # Flask's dev server (DevelopmentConfig)
  flask_app.py                 # PRODUCTION entry point: gunicorn imports `app` from
                                # here directly (ProductionConfig); no app.run() call
  seed.py                     # wipes + repopulates the database with Faker demo data
  Mechanic_Shop_API.postman_collection.json
  .github/
    workflows/
      ci_cd.yml
  app/
    __init__.py                # app factory (create_app()); also wires up the
                                # Swagger UI blueprint at /api/docs
    extensions.py               # shared db / ma / limiter / cache instances
    error_handlers.py           # global JSON error handlers
    logging_config.py           # structured stdout logging + per-request
                                 # correlation IDs (X-Request-ID)
    static/
      swagger.yaml               # OpenAPI/Swagger 2.0 spec -- every path and
                                 # definition for all four resources
    utils/
      __init__.py
      util.py                   # encode_token/encode_mechanic_token, token_required,
                                 # mechanic_token_required, manager_required
      errors.py                 # validation_error_response() -- shared 400 envelope
      pagination.py              # paginate_query() -- shared pagination, used by
                                 # every list route across all four blueprints
    services/
      __init__.py
      customer_service.py         # duplicate-email check, service-history policy,
                                   # account anonymization
      mechanic_service.py         # duplicate-email check, sort-endpoint helpers
      service_ticket_service.py   # assignment checks, stock allocation + price
                                   # snapshotting, bulk-mechanic-id resolution
      inventory_service.py        # duplicate-name check, used-part delete block
      uniqueness.py                # shared value_taken() query, used by the three
                                    # duplicate-email/name checks above
    models/
      __init__.py
      customer.py                # includes password_hash, deleted_at
      mechanic.py                 # includes password_hash, role; salary is Decimal
      service_ticket.py           # includes status, cost; service_date is Date
      service_mechanics.py        # bare db.Table junction (Mechanic <-> ServiceTicket)
      inventory.py                 # name, price, quantity_on_hand
      ticket_part.py               # MODELED junction (ServiceTicket <-> Inventory):
                                    # quantity, unit_price
    blueprints/
      __init__.py
      customer/
        __init__.py
        routes.py                 # CRUD + login + my-tickets + pagination
        schemas.py                # CustomerSchema, LoginSchema
      mechanic/
        __init__.py
        routes.py                 # CRUD + login + sorting endpoints, role-gated
        schemas.py                # MechanicSchema, LoginSchema, VALID_ROLES
      service_ticket/
        __init__.py
        routes.py                 # CRUD + status/edit/bulk-edit/add-part, role-gated
        schemas.py                # ServiceTicketSchema + supporting schemas,
                                   # VALID_STATUSES/OPEN_STATUSES/CLOSED_STATUSES
      inventory/
        __init__.py
        routes.py                 # CRUD, manager-gated writes
        schemas.py                # InventorySchema
      health/
        __init__.py
        routes.py                 # GET /health (liveness) and GET /health/db (db connectivity check)
  tests/
    __init__.py
    conftest.py                 # fixtures, payload helpers, manager/mechanic bootstrap
    test_customer_model.py
    test_mechanic_model.py
    test_service_ticket_model.py
    test_inventory_model.py
    test_customer_routes.py     # includes pagination tests
    test_mechanic_routes.py
    test_mechanic_auth.py
    test_mechanic_sorting.py
    test_mechanic_caching.py
    test_service_ticket_routes.py
    test_ticket_parts.py         # add-part: stock decrement, over-allocation
    test_inventory_routes.py
    test_customer_auth.py
    test_customer_deletion.py
    test_rate_limiting.py
    test_error_handlers.py
    test_service_mechanics.py    # composite-PK uniqueness at the DB level
    test_services.py             # direct unit tests for app/services/, no Flask/HTTP
    test_health.py                # /health (no database access) and /health/db (reachable and simulated-outage cases)
    test_config.py                # ProductionConfig: pool_pre_ping enabled (Neon)
    unittest_suite/              # separate unittest-based suite (see Testing section);
      __init__.py                 # required so `unittest discover` finds this package;
                                   # pytest skips it entirely via conftest.py's collect_ignore
      test_customers.py
      test_mechanics.py
      test_service_tickets.py
      test_inventory.py
```

---

## Architecture Notes

### On the ERD-fidelity principle -- a correction

An earlier version of this README justified matching the class-provided ERD's exact column types (`service_date` as `VARCHAR`, `salary` as `FLOAT`) by claiming these models were "graded against this specific diagram." On review of the actual assignment instructions, **that was never true** -- the assignment specifies required fields, routes, and schemas, but says nothing about strict type fidelity to the diagram. That framing was a design principle introduced along the way, not an instructor requirement, and this README previously stated it inaccurately. Having confirmed that, `service_date` was changed to a real `Date` column and `salary`/`cost` to `Decimal`, both textbook-correct choices this project can now make freely.

### Why not a single `app.py`, like the lesson shows?

Wrapping app creation in `create_app()` (the Application Factory pattern) means each test can get a fresh, fully isolated app backed by an in-memory database, without ever touching real data -- a single module-level `app = Flask(__name__)` gets created once, permanently wired to the real database, the moment the file is imported.

### Blueprints, one folder per resource

Each resource's routes and schema live together in their own folder under `app/blueprints/`. Each blueprint's `__init__.py` creates the `Blueprint` object, then imports its own `routes.py` at the very bottom, avoiding a circular import.

### Provider-style separation

- `app/extensions.py` holds `db`, `ma`, `limiter`, and `cache`, kept separate from `app/__init__.py` to avoid a circular import between model/schema files and the app factory.
- `app/utils/util.py` holds both token flows and all three access-control decorators, so every blueprint imports from one place rather than duplicating auth logic.
- **`manager_required`'s inner wrapper parameter is named `requester_id`, not `mechanic_id`** -- several routes it decorates (`update_mechanic`, `delete_mechanic`, `assign_mechanic`, `remove_mechanic`) have a URL parameter _also_ named `mechanic_id`. Flask passes URL parameters as keyword arguments, so if the wrapper's own parameter shared that name, Python would raise "got multiple values for argument" the moment both tried to bind to the same name -- a real bug caught while writing this feature's tests, not merely a style choice.
- **`app/utils/pagination.py`'s `paginate_query()`** exists because four different list routes were each independently parsing `?page`/`?page_size`, counting, running the offset/limit query, and building the same response envelope -- Pylint's duplicate-code check correctly flagged that once several copies existed. Every route now just builds its own base SQLAlchemy query (with whatever `WHERE` clauses it needs) and hands it to this one function.
- **`app/services/`** holds this project's business rules, separated from the route handlers that used to contain them inline. A route's job is now: parse the request, call the relevant service function(s), shape the response -- the actual decisions (is this email taken, can this many of this part be allocated, does this customer have service history) live in one service module per resource, independent of Flask or HTTP status codes. A service function returns data or an error description; it never calls `db.session.commit()` itself -- the calling route still owns the transaction, so a route that needs to make several service calls before deciding whether to commit still can. This is a service-layer pattern, deliberately chosen over a repository-layer pattern: this project's routes were never doing much raw query-building by the time this layer was added (most reads already went through `paginate_query()` or a plain `db.session.get()`), so there was little left for a repository layer to abstract -- the real complexity was always in the business rules themselves.
- `cache = Cache()` in `extensions.py` is created with no config, so `TestingConfig` can override the backend (`SimpleCache` vs `NullCache`) through `app.config` rather than the constructor overriding it.
- `limiter = Limiter(..., default_limits=[...])` sets its global floor on the constructor, matching this project's `init_app()`-based wiring elsewhere.
- `ServiceTicketSchema`, `MechanicSchema`, and `InventorySchema` all declare money fields as `fields.Decimal(as_string=True, places=2, ...)` -- serializing a fixed-precision string (`"450.00"`) so every money value in the API formats identically, while still accepting an int/float/string on input.
- `VALID_ROLES`, `VALID_STATUSES`, `OPEN_STATUSES`, and `CLOSED_STATUSES` are each defined once, in their owning schema module, and imported wherever else they're needed -- so the set of valid values and the routes that depend on it can never drift out of sync.
- `TicketPart`'s primary key is the `(ticket_id, inventory_id)` pair (not its own `id` column), so a part can only ever have one line per ticket -- adding the same part again increases that line's `quantity` instead of creating a duplicate row.

---

## Testing

### Automated tests

Run the full suite:

```powershell
python -m pytest -v
```

Currently: **199 tests, all passing.**

- **`test_customer_model.py`** / **`test_customer_routes.py`** -- creation, uniqueness, auth/ownership on update/delete, pagination.
- **`test_customer_auth.py`** -- login, password-never-leaked, `my-tickets` token enforcement and scoping.
- **`test_customer_deletion.py`** -- soft-delete anonymization; the no-service-history-only delete policy; token invalidation on closure; email reuse after closure.
- **`test_mechanic_model.py`** / **`test_mechanic_routes.py`** -- creation (manager-only), salary-visibility rules, pagination on the roster.
- **`test_mechanic_auth.py`** -- mechanic login, deleted-mechanic token invalidation, role changes taking effect without re-login.
- **`test_mechanic_sorting.py`** -- most/open/closed-ticket sorting, `?order=asc`.
- **`test_mechanic_caching.py`** -- `GET /mechanics` cache and invalidation, including that a write invalidates every cached page, not just page 1.
- **`test_service_ticket_model.py`** / **`test_service_ticket_routes.py`** -- creation, status updates (now ownership-gated), description/cost edits, single-action and bulk mechanic assignment, pagination.
- **`test_inventory_model.py`** / **`test_inventory_routes.py`** -- creation, uniqueness, role-gated CRUD, the used-part delete block.
- **`test_ticket_parts.py`** -- `add-part`: stock decrement, quantity-bump on repeat add, over-allocation rejection, price-snapshot immutability, assignment-based authorization.
- **`test_rate_limiting.py`** -- every route-specific limit, the global default, and that a bootstrapped manager/mechanic doesn't itself count toward any limit.
- **`test_error_handlers.py`** -- consistent JSON across every failure mode.
- **`test_service_mechanics.py`** -- the composite primary key on `service_mechanics` rejecting a duplicate assignment row at the database level.
- **`test_services.py`** -- direct unit tests for `app/services/`, calling each business-rule function with no Flask/HTTP layer involved at all.
- **`test_config.py`** -- `ProductionConfig` keeps `pool_pre_ping` enabled, which Neon's idle-suspend behavior depends on.

Tests run against a temporary in-memory SQLite database (`TestingConfig`), never the real MySQL database. Since there's no API route to create the first manager account (by design), tests bootstrap one directly via a `seed_manager()`/`create_manager()` helper in `conftest.py`, then log in through the _real_ `/mechanics/login` route.

### Second suite: `unittest`, one file per blueprint

A separate suite exists specifically to satisfy a later assignment's own literal requirement (`unittest`, not `pytest`; one test file per blueprint; run via `python -m unittest discover tests`), alongside the primary pytest suite above rather than replacing it:

```powershell
python -m unittest discover tests
```

Currently: **62 tests, all passing** (`tests/unittest_suite/test_customers.py`, `test_mechanics.py`, `test_service_tickets.py`, `test_inventory.py` -- at least one success case and one failure case per route).

This suite lives in its own subfolder, `tests/unittest_suite/` (with its own `__init__.py`, required for `unittest discover` to find it at all), rather than directly inside `tests/`. That separation exists for one concrete reason: `pytest` automatically collects and runs `unittest.TestCase` classes too, by design -- without the subfolder, a plain `pytest` run would silently execute both suites together and report a misleading combined total instead of this project's real pytest count. `conftest.py` declares `collect_ignore = ["unittest_suite"]` (placed after its imports, not before -- Pylint flags import-position otherwise) so `pytest` skips that subfolder entirely, while `python -m unittest discover tests` -- which has its own independent discovery logic and never reads `conftest.py` -- still finds and runs it normally.

Both suites reuse the exact same plain-function helpers from `conftest.py` (`make_customer_payload`, `login_customer`, `create_manager`, etc.) rather than each suite reimplementing its own setup logic -- those helpers were never pytest-specific to begin with; they just take `client`/`db` as arguments.

### Testing with Postman

Every endpoint was also manually verified against the real running app and real MySQL database. The collection is exported as `Mechanic_Shop_API.postman_collection.json`. For protected routes, log in first (`POST /customers/login` or `POST /mechanics/login`) and use the returned `auth_token` as `Bearer <token>` in the `Authorization` header -- each login request's Scripts/Tests tab auto-saves the token into a collection variable (`auth_token`, `manager_token`, or `mechanic_token`) so it doesn't need to be copied by hand.

---

## CI/CD

`.github/workflows/ci_cd.yml` has three jobs, run on every push and pull request to `main`:

1. **`test`** -- installs dependencies from `requirements.txt`, then runs four gates in sequence: the pytest suite (with coverage measured and enforced via `--cov-fail-under=90`, a report uploaded as a build artifact), the separate `unittest` suite (`python -m unittest discover tests`), then Pylint. All must pass for the job to succeed. `TestingConfig` sets its own fixed `SECRET_KEY`, so this job never needs the real one, and needs no database service or secrets configured at all.
2. **`deploy`** -- depends on `test` (`needs: test`), and only runs on an actual push to `main` (not a pull request, so unmerged code is never deployed). If `test` fails, this job never runs at all. On success, it calls Render's deploy API directly (`johnbeynon/render-deploy-action`, authenticated with the `RENDER_API_KEY` and `SERVICE_ID` repository secrets) to trigger a real deployment of the live site.
3. **`rollback`** -- depends on `deploy` (`needs: deploy`), and only runs if `deploy` itself failed (`if: failure() && needs.deploy.result == 'failure'`) -- not if `test` failed upstream and `deploy` never ran at all, since in that case production is still running whatever deployed successfully last time and there's nothing new to roll back from. When it does run, it calls Render's API directly: first `GET .../deploys?status=live` to find the most recent deploy that was actually serving traffic successfully, then `POST .../rollback` with that deploy's id to restore it -- automatically, without anyone needing to notice the failed deploy and roll back by hand first.

Originally built ahead of any assignment requiring it (carried over from an earlier project's CI/CD habits) as test-and-lint only. The "Intro to CI/CD and GitHub Actions" lesson later made a workflow like this an explicit requirement, and the "API Deployment and CI/CD Pipeline" assignment added the `deploy` job -- since a `test` job already existed, each was extended rather than rebuilt from scratch.

Render also offers a built-in "After CI Checks Pass" auto-deploy option, which reads GitHub's own check status and deploys automatically with no separate job or secrets needed at all -- genuinely the simpler path. The explicit `deploy` job above was used instead: the assignment requires a GitHub Actions deploy job gated with `needs: test` by name, and more generally, this checkout → build → test → gated-deploy shape is the standard CI/CD pattern across providers, not something specific to Render -- worth knowing on its own terms, not just as a Render shortcut. Render's own Auto-Deploy setting is switched off, so this workflow is the only path to production.

---

## Deployment

The API is live at **[mechanic-project.onrender.com](https://mechanic-project.onrender.com)**, with interactive documentation at **[mechanic-project.onrender.com/api/docs](https://mechanic-project.onrender.com/api/docs)**.

The app is split across two hosts. The web service runs on [Render](https://render.com) (free tier), serving this app via Gunicorn. The PostgreSQL database runs on [Neon](https://neon.com) (free plan). Both were set up by hand through each provider's dashboard, not via code -- there's no infrastructure-as-code file in this repo. The two are connected by one environment variable, `SQLALCHEMY_DATABASE_URI`, set in Render's dashboard to Neon's connection string.

The database originally lived on Render too, but Render's free Postgres expires after a set period, so it moved to Neon (see the 2026-11-09 changelog entry).

### Demo Credentials for Grading

There's no API route to create the first manager account -- by design, every mechanic account after the first is created by an existing manager (see [Roles & Authorization](#roles--authorization)). To let a grader exercise manager-only routes against the live API without needing to seed their own account, here's a manager account created specifically for this purpose:

```
email: manager@demo.com
password: manager
```

Log in via `POST /mechanics/login` on the [live Swagger docs](https://mechanic-project.onrender.com/api/docs), then use the "Authorize" button with the returned token (`Bearer <token>`) to access manager-only endpoints (creating mechanics, viewing the full roster with salaries, creating service tickets, managing inventory, etc.). This account exists only for grading/demo purposes and isn't tied to a real person.

### How local development and production differ

|            | Local development (`run.py`)         | Local Docker (`docker compose up`)            | Production (`flask_app.py`)                           |
| ---------- | ------------------------------------ | --------------------------------------------- | ----------------------------------------------------- |
| Config     | `DevelopmentConfig`                  | `ProductionConfig`                            | `ProductionConfig`                                    |
| Database   | Local MySQL                          | PostgreSQL container (`postgres:16`)          | Neon-hosted PostgreSQL                                |
| Server     | Flask's own dev server (`app.run()`) | Gunicorn, in the API container                | Gunicorn (`gunicorn flask_app:app`)                   |
| Debug mode | On                                   | Explicitly off                                | Explicitly off                                        |
| Secrets    | `.env` file (gitignored)             | Local practice values in `docker-compose.yml` | Real environment variables, set in Render's dashboard |

`flask_app.py` exists specifically so gunicorn has a plain `app` object to import, with no `app.run()` call -- gunicorn _is_ the server, so calling `app.run()` there as well would start a redundant second server inside the first. `run.py` is untouched and still used for all local development.

### A real deployment issue worth documenting

`ProductionConfig`'s database URI isn't just `os.getenv("SQLALCHEMY_DATABASE_URI")` -- it rewrites the URL's scheme from `postgresql://` to `postgresql+psycopg2://` before SQLAlchemy ever sees it:

```python
_raw_db_uri = os.getenv("SQLALCHEMY_DATABASE_URI")
SQLALCHEMY_DATABASE_URI = (
    _raw_db_uri.replace("postgresql://", "postgresql+psycopg2://", 1)
    if _raw_db_uri
    else None
)
```

Without this, the live deploy failed with `ModuleNotFoundError: No module named 'psycopg'` -- **not** `psycopg2`, the package actually installed. SQLAlchemy 2.0+ treats a bare `postgresql://` URL as a request for its newer default driver, `psycopg` (psycopg3, an entirely separate package from `psycopg2`), unless the URL names a driver explicitly. This project installs `psycopg2-binary` deliberately (see below), so the URL has to say so. This surfaced only once connecting to a real Postgres database -- local testing uses MySQL/SQLite, so nothing earlier in development could have caught it.

Also: `psycopg2-binary` is used instead of plain `psycopg2`. The non-binary package compiles C extensions against system PostgreSQL libraries at install time; Render's build environment doesn't reliably have those available, and the build failed with `ModuleNotFoundError: No module named 'psycopg2'` until switched to `-binary`, which ships precompiled.

### Running on Neon: scale-to-zero and `pool_pre_ping`

Neon suspends a database's compute after 5 minutes without activity and wakes it automatically on the next query, a few hundred milliseconds later. The catch is that suspending drops every open connection, and SQLAlchemy's connection pool doesn't know that -- it would hand the next request a dead connection and the request would fail. `ProductionConfig` handles this with:

```python
SQLALCHEMY_ENGINE_OPTIONS = {"pool_pre_ping": True}
```

Pre-ping runs a quick test on each pooled connection before using it and quietly replaces any that are dead. `tests/test_config.py` checks that this setting stays on.

### Moving the database to a new host

This is how the data got from Render to Neon, and it works the same way for any Postgres-to-Postgres move:

```powershell
pg_dump --no-owner --no-acl -f backup.sql "<old connection string>"
psql "<new connection string>" -f backup.sql
```

`--no-owner` and `--no-acl` leave out the old provider's role names, which don't exist on the new one. After restoring, compare row counts per table, then update `SQLALCHEMY_DATABASE_URI` in Render and redeploy. `*.sql` is gitignored because a dump contains real data.

### Redeploying

Render's own Auto-Deploy is **off**. The only way to deploy is: push to `main`, let the `test` job in CI pass, and the `deploy` job (gated on it) triggers automatically. See [CI/CD](#cicd).

### Monitoring

Two separate layers catch two separate kinds of failure:

- **A bad deploy** (new code that's broken) is caught by CI itself: the `test` job gates `deploy`, and if a push to `main` somehow still results in a failed `deploy`, the `rollback` job (see [CI/CD](#cicd)) automatically restores the last known-good deploy without anyone needing to notice and act first.
- **The live site going down between deploys** (the free-tier instance spinning down, an unrelated outage) is what `GET /health` is for. It returns 200 whenever the web process is up and is actively polled every 5 minutes by [UptimeRobot](https://uptimerobot.com), which alerts by email the moment a check fails. It deliberately does not query the database, because Neon's free tier has a monthly compute allowance and a query every 5 minutes would keep the database awake all day. `GET /health/db` checks real database connectivity and is meant for manual use. Public status page: [stats.uptimerobot.com/jEhsNGcGXP](https://stats.uptimerobot.com/jEhsNGcGXP).
- **A note on the free tier:** this project runs on Render's free instance type, which spins down after ~15 minutes of inactivity. The first request after a period of idleness can take 30-60+ seconds to respond while the instance wakes back up, which will occasionally show as a brief "down" blip in the uptime monitor even though nothing is actually broken. A paid Render instance (or a scheduled keep-alive ping) would eliminate this; it's left as-is here since it's a hosting-tier tradeoff, not a code defect. The database has its own, much shorter version of the same behavior: Neon suspends idle compute after 5 minutes and wakes it on the next query, and `pool_pre_ping` (see above) keeps that from showing up as an error.

Beyond uptime, every request is logged as a single structured line (`app/logging_config.py`): method, path, status code, and duration, tagged with a short request-correlation ID that's also echoed back to the client as an `X-Request-ID` response header. Render's own **Logs** tab (Dashboard → service → Logs) is where these are read in practice -- there's no separate logging service wired up, which would be real added value at a larger scale but is out of scope for a single-service project like this one (see [Future Extensions](#future-extensions)). The same correlation ID is attached to whatever an unhandled exception logs (`error_handlers.py`'s existing `app.logger.exception` call), so a user-reported failure and its server-side traceback can be matched by ID rather than by guessing from a timestamp.

---

## Future Extensions

Ideas deliberately scoped out of this project, to keep each round of work focused:

- **A third "owner" tier**, distinct from "manager," if a shop with a single owner and multiple managers needed a further-restricted permission.
- **Software-vendor-level administration** spanning multiple shops (a true multi-tenant SaaS model) -- a substantially larger system than a single-shop API.
- **Enforced status transitions** (e.g. blocking a jump straight from "Pending" to "Paid") via a real state machine, rather than the current flat, freely-settable `status` field.
- **A staff-side "anonymize this account" route** for a customer _with_ service history, for a legitimate privacy request or after a retention period -- today, only a customer with zero tickets can close their own account, by design; a manager-initiated path for the with-history case was deliberately left unbuilt.
- **A richer junction between `Mechanic` and `ServiceTicket`**, upgrading `service_mechanics` from a `db.Table` (now with a composite primary key, but still just a link) to a full model, adding `assigned_at`, `role_on_ticket` (e.g. lead vs. assisting), and a separate per-mechanic work log (task description, date, hours) -- so "who did the hardest work" can be judged from real task detail and time spent, not just headcount. `TicketPart` (`Inventory` ↔ `ServiceTicket`) already demonstrates this same modeled-junction pattern for parts; this would apply the same idea to mechanic assignment.
- **Auth0 as a frontend-facing auth provider**, covered in its own course lesson but marked not required for this project and deliberately left unbuilt -- confirmed with engineering student support as unnecessary for this submission. Auth0 is a _replacement_ authentication strategy, not an addition -- it would mean either running two competing auth systems side by side or rebuilding this project's existing, fully-tested two-token JWT model, and the lesson's own setup assumes a React frontend already wrapping itself in `<Auth0Provider>`, which this backend-only project doesn't have. The lesson frames it as something to return to "during your tech residency as you work with a frontend developer to connect both ends" -- exactly the scenario it would actually apply to, rather than a backend API with no frontend of its own.

### Ideas for production hardening

Two GitHub Copilot code review passes suggested improvements genuinely worth having in a real deployment, but out of scope for this project as a course submission. Recorded here rather than built. Three items this list previously held -- a service layer, OpenAPI/Swagger documentation, and request correlation IDs -- have since been acted on (see the Changelog) and are no longer listed as deferred.

- **Optimistic concurrency on `PUT` routes** (an ETag or `updated_at` check), to prevent one update from silently overwriting another made a moment earlier.
- **A standardized error-response contract** across every blueprint -- a consistent shape (code, message, details, field names where relevant), centralized via custom exception classes or a single API-error helper, rather than each route independently building its own `jsonify({"error": ...})` call. Would also make the Swagger docs' error examples more uniform than they are today.
- **Structured audit logging** for sensitive actions -- role changes, deletions, ticket status transitions, inventory mutations -- so there's a record of who changed what and when, beyond what the database itself shows. (Distinct from the per-request logging added in the 2026-10-21 changelog entry: that logs every request/response at the transport level; this would be a second, business-level log of specifically who changed what domain data.)
- **Enforced ticket status transitions** via a real state machine (e.g. disallowing a jump backward from `Paid` to `In Progress`), already noted above as its own item.
- **Performance testing and indexing** for the sorting/pagination endpoints at real scale (e.g. indexes on `status`, `customer_id`, and the junction tables), since none of this project's endpoints have been load-tested.
- **Redis-backed cache and rate-limit stores**, replacing the current in-memory ones -- necessary for correctness the moment this API runs as more than one process, since in-memory state isn't shared across processes. The Kubernetes setup (2 replicas) makes this concrete: each pod keeps its own rate-limit counts and cache, so a client whose requests are spread across both pods could make roughly twice the intended number of requests.
- **Expanded test coverage**: malformed-JSON bodies, empty-body edge cases beyond the ones already covered, pagination boundary values, and negative-number cases for every numeric field (not just the ones already tested), plus asserting exact error-message text (not just status codes) on the highest-value negative tests, such as duplicate-name and not-found cases.
- **Property-based testing** for validators (VIN format, pagination parameters, quantity ranges) to stress unusual inputs beyond the specific cases this project's tests cover.
- **Additional security-hardening tests** around token tampering, expired tokens, and mixed token-type misuse, systematically applied across every protected route rather than the representative cases already covered.
- **Additional filters/search** on the ticket and inventory list endpoints (e.g. filter tickets by status or customer, filter inventory by low-stock threshold), beyond the pagination these endpoints already support.

---

## Submission Checklist

- [x] Blueprints registered for `customer`, `mechanic`, `service_ticket`, and `inventory`, each with its own `url_prefix`
- [x] Full CRUD implemented for `Customer`, `Mechanic`, and `Inventory`; `ServiceTicket` create/list/status/edit/assign/remove/add-part (no full update/delete on the ticket itself, by design)
- [x] Marshmallow schemas validate and serialize every resource
- [x] Role-based JWT authentication: customer and mechanic login, manager-only vs. any-mechanic vs. assigned-mechanic route access, ownership checks throughout
- [x] Rate limiting and caching, reasoned per route
- [x] Pagination on every list route (`customers`, `mechanics`, `service-tickets`, `my-tickets` x2, `inventory`)
- [x] `TicketPart` is a modeled junction table with `quantity` and `unit_price` (optional challenge)
- [x] Inventory stock (`quantity_on_hand`) decrements automatically on use and blocks over-allocation
- [x] Every error response, including validation failures, shares one consistent `{"error": ...}` envelope
- [x] `seed.py`: Faker-driven demo data with a documented, predictable local password scheme
- [x] Postman collection included in the repo and covers every endpoint, including auth, role-rejection, and business-rule-conflict cases
- [x] Interactive Swagger documentation at `/api/docs`, covering every endpoint's paths, request/response definitions, and error cases, verified live against the running server
- [x] 201 automated tests passing (`python -m pytest -v`), with coverage measured and enforced in CI (`--cov-fail-under=90`, actual ~97%)
- [x] Separate `unittest`-based suite (62 tests, one file per blueprint) passing via `python -m unittest discover tests`, per the TDD assignment's literal requirement
- [x] Business logic extracted into a service layer (`app/services/`), separate from route handlers, across all four blueprints
- [x] Pylint clean (`python -m pylint app tests config.py`)
- [x] CI workflow passing on GitHub Actions
- [x] Deployed and live on Render (served via Gunicorn), backed by a PostgreSQL database on Neon
- [x] Containerized with Docker: a `Dockerfile` for the API and a `docker-compose.yml` that runs it alongside a PostgreSQL database locally
- [x] Deployed to a local Kubernetes cluster (`k8s/`): 2 API replicas with readiness/liveness probes on `/health`, PostgreSQL with persistent storage, self-healing and scaling verified by hand
- [x] Swagger docs work on both the live domain and a local Docker run (no hardcoded `host`, so requests go to whichever server serves the docs)
- [x] CI/CD: a `deploy` job in `ci_cd.yml`, gated with `needs: test`, triggers a real deployment only after the full test suite and lint pass; Render's own Auto-Deploy is off so this is the only path to production
- [x] CI/CD: a `rollback` job automatically restores the last known-good deploy if `deploy` itself fails
- [x] Monitoring: `GET /health` reports liveness for uptime monitoring without touching the database, `GET /health/db` checks real database connectivity on demand; every request is logged with a correlation ID (`X-Request-ID`) tying client, server log, and any unhandled-exception traceback together
