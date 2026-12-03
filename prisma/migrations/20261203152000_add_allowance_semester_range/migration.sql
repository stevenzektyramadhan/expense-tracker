-- Add multi-month period range support for semester allowances (additive & backward-compatible).
-- Preserves existing month/year columns and unique anchor index so live monthly/weekly rows keep working.

ALTER TABLE "public"."allowances"
  ADD COLUMN IF NOT EXISTS "end_month" INTEGER,
  ADD COLUMN IF NOT EXISTS "end_year" INTEGER,
  ADD COLUMN IF NOT EXISTS "start_ym" INTEGER,
  ADD COLUMN IF NOT EXISTS "end_ym" INTEGER;

UPDATE "public"."allowances"
SET
  "end_month" = COALESCE("end_month", "month"),
  "end_year" = COALESCE("end_year", "year"),
  "start_ym" = COALESCE("start_ym", ("year" * 100) + "month"),
  "end_ym" = COALESCE("end_ym", ("year" * 100) + "month")
WHERE "end_month" IS NULL
   OR "end_year" IS NULL
   OR "start_ym" IS NULL
   OR "end_ym" IS NULL;

CREATE INDEX IF NOT EXISTS "allowances_user_id_start_ym_end_ym_idx"
ON "public"."allowances" ("user_id", "start_ym", "end_ym");
