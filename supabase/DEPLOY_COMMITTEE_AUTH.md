# Deploy committee-auth from GitHub

This workflow is deliberately **manual**. A push or merge does not deploy to production.

## One-time repository configuration

In GitHub repository Settings:

1. Secrets and variables → Actions → New repository secret:
   - Name: `SUPABASE_ACCESS_TOKEN`
   - Value: a Supabase Personal Access Token.
2. Secrets and variables → Actions → Variables → New repository variable:
   - Name: `SUPABASE_PROJECT_REF`
   - Value: `ujziadzgwbfmqjdmwtxj`

Never add the Supabase service-role key, anon key, database password, or personal access token to source files.

## Before first deployment

Apply the SQL migration in `supabase/migrations` once in the target Supabase project's SQL Editor. The Edge Function uses the RPC created by that migration and deliberately fails closed if the limiter is unavailable.

## Deploy

After the migration is applied and the code has passed review:

1. Merge the reviewed pull request into `main`.
2. Open GitHub Actions → Committee Auth Edge Function.
3. Run workflow from `main`, check `deploy_production`, and confirm.

The workflow only deploys when manually dispatched from `main` with the confirmation enabled.
