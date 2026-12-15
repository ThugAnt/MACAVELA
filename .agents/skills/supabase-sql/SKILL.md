---
name: supabase-sql
description: Use for Supabase/Postgres SQL, RLS, triggers, functions and Flutter Supabase client work in MACAVELA. Adapted from supabase/agent-skills (MIT, official) and ariaramin/flutter-skills flutter-supabase-engineering (MIT).
---

# Supabase + Postgres rules (MACAVELA)

## Project rules (always)
- The user runs SQL by hand in Supabase SQL Editor. Give the full SQL in chat as written text to copy-paste, even if the file exists in the repo. Keep it short: only the changed part unless a full file is needed.
- SQL files live in `supabase/*.sql` and are safe to re-run (`create table if not exists`, `create or replace`, `drop policy/trigger if exists`).
- When practical, test SQL on a local temp PostgreSQL first (psql `-v ON_ERROR_STOP=1`) and report function/trigger counts.
- Reply in Azerbaijani, short and plain.

## Security rules
- Enable RLS on every table in `public`. `TO authenticated` alone is not authorization: also add an ownership predicate in `USING`, e.g. `user_id = (select auth.uid())`.
- UPDATE needs a SELECT policy too. UPDATE policy needs both `USING` and `WITH CHECK`.
- Never use `user_metadata` for authorization. Use `profiles.role` or `app_metadata`.
- `SECURITY DEFINER` functions are callable by all roles by default: after creating one, run `revoke all on function ... from public, authenticated`, set `search_path = public, pg_temp`, and check `auth.uid()` inside when needed. Trigger functions stay `security definer` only because they write rows for other users.
- Views: use `WITH (security_invoker = true)`.
- Grant explicit privileges to `authenticated` for new tables. Revoke what is not needed (for example `notifications` is insert-only through triggers).
- Never put the `service_role` key in Flutter code.
- Do not use `auth.role()`. Use the `TO` clause.

## SQL best practices
- Index the columns used in queries and RLS predicates, e.g. `(user_id, created_at desc)`.
- Safe text: `coalesce(nullif(btrim(x), ''), 'default')`.
- In update triggers, stop when nothing changed: `if old.col is not distinct from new.col then return null; end if;` to avoid duplicate notifications.
- On error, read the real Postgres error code and message. Do not retry the same statement more than 2-3 times. When unsure, read https://supabase.com/docs/guides/monitoring-and-debugging.md

## Flutter + Supabase
- Init `supabase_flutter` once. Do not create clients, queries or streams in `build()`.
- Select only needed columns, filter on the server, use `.maybeSingle()` when a row may be absent.
- Keep Supabase error types inside the data layer and map them to app failures.
- Test RLS and triggers against real Postgres, not mocks.
