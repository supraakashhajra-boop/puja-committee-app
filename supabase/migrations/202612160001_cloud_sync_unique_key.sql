-- Puja Committee App V2.27.6
-- Required for Supabase upsert(..., { onConflict: 'entity,record_key' }).
-- Safe guard: abort without changing data if keys are missing or duplicated.

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM public.committee_app_records
    WHERE record_key IS NULL OR btrim(record_key) = ''
  ) THEN
    RAISE EXCEPTION
      'Migration stopped: committee_app_records contains NULL or empty record_key values. Review and repair those rows before retrying.';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.committee_app_records
    GROUP BY entity, record_key
    HAVING COUNT(*) > 1
  ) THEN
    RAISE EXCEPTION
      'Migration stopped: duplicate (entity, record_key) pairs exist. Reconcile duplicates before retrying.';
  END IF;
END
$$;

ALTER TABLE public.committee_app_records
  ALTER COLUMN record_key SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS
  committee_app_records_entity_record_key_uidx
ON public.committee_app_records (entity, record_key);
