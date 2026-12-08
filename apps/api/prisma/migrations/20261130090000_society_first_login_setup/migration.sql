-- Issue #271: first-sign-in society setup for Society Officers.
-- Additive and nullable: existing rows keep working unchanged.
ALTER TABLE platform_accounts
  ADD COLUMN society_setup_completed_at TIMESTAMPTZ(3);

ALTER TABLE societies
  ADD COLUMN location_accuracy_m DOUBLE PRECISION,
  ADD COLUMN location_captured_at TIMESTAMPTZ(3),
  ADD CONSTRAINT societies_location_accuracy_positive
    CHECK (location_accuracy_m IS NULL OR location_accuracy_m > 0);
