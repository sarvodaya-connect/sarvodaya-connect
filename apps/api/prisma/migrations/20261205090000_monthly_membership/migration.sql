-- Issue #273: monthly membership submissions (V6 M06mm) and corrections the
-- assigned SPC reviews (M06mr / M06mrv). Nothing existing changes: the
-- society's membership columns and society_membership_counts stay as they
-- are, and older records gain no age-by-gender figures.
CREATE TYPE membership_correction_status AS ENUM ('PENDING', 'APPROVED', 'REJECTED');

CREATE TABLE monthly_membership_submissions (
  id UUID NOT NULL,
  society_id UUID NOT NULL,
  month DATE NOT NULL,
  male_18_plus INTEGER NOT NULL,
  female_18_plus INTEGER NOT NULL,
  male_under_18 INTEGER NOT NULL,
  female_under_18 INTEGER NOT NULL,
  total INTEGER NOT NULL,
  client_mutation_id UUID NOT NULL,
  submitted_by_id VARCHAR(64) NOT NULL,
  submitted_by_name VARCHAR(150) NOT NULL,
  submitted_by_role VARCHAR(40),
  submitted_at TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT monthly_membership_submissions_pkey PRIMARY KEY (id),
  CONSTRAINT monthly_membership_submissions_society_id_fkey FOREIGN KEY (society_id)
    REFERENCES societies(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT monthly_membership_submissions_counts
    CHECK (male_18_plus >= 0 AND female_18_plus >= 0 AND male_under_18 >= 0 AND female_under_18 >= 0),
  CONSTRAINT monthly_membership_submissions_total
    CHECK (total = male_18_plus + female_18_plus + male_under_18 + female_under_18),
  CONSTRAINT monthly_membership_submissions_first_of_month
    CHECK (EXTRACT(DAY FROM month) = 1)
);

CREATE UNIQUE INDEX monthly_membership_submissions_society_id_month_key
  ON monthly_membership_submissions(society_id, month);
CREATE UNIQUE INDEX monthly_membership_submissions_submitted_by_id_client_mutat_key
  ON monthly_membership_submissions(submitted_by_id, client_mutation_id);
CREATE INDEX monthly_membership_submissions_month_idx
  ON monthly_membership_submissions(month);

CREATE TABLE monthly_membership_corrections (
  id UUID NOT NULL,
  submission_id UUID NOT NULL,
  male_18_plus INTEGER NOT NULL,
  female_18_plus INTEGER NOT NULL,
  male_under_18 INTEGER NOT NULL,
  female_under_18 INTEGER NOT NULL,
  total INTEGER NOT NULL,
  reason VARCHAR(500) NOT NULL,
  status membership_correction_status NOT NULL DEFAULT 'PENDING',
  client_mutation_id UUID NOT NULL,
  requested_by_id VARCHAR(64) NOT NULL,
  requested_by_name VARCHAR(150) NOT NULL,
  requested_by_role VARCHAR(40),
  requested_at TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  reviewed_by_id VARCHAR(64),
  reviewed_by_name VARCHAR(150),
  reviewed_by_role VARCHAR(40),
  reviewed_at TIMESTAMPTZ(3),
  review_comment VARCHAR(500),
  CONSTRAINT monthly_membership_corrections_pkey PRIMARY KEY (id),
  CONSTRAINT monthly_membership_corrections_submission_id_fkey FOREIGN KEY (submission_id)
    REFERENCES monthly_membership_submissions(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT monthly_membership_corrections_counts
    CHECK (male_18_plus >= 0 AND female_18_plus >= 0 AND male_under_18 >= 0 AND female_under_18 >= 0),
  CONSTRAINT monthly_membership_corrections_total
    CHECK (total = male_18_plus + female_18_plus + male_under_18 + female_under_18),
  CONSTRAINT monthly_membership_corrections_reviewed
    CHECK ((status = 'PENDING') = (reviewed_at IS NULL))
);

CREATE UNIQUE INDEX monthly_membership_corrections_requested_by_id_client_mutat_key
  ON monthly_membership_corrections(requested_by_id, client_mutation_id);
CREATE INDEX monthly_membership_corrections_submission_id_requested_at_idx
  ON monthly_membership_corrections(submission_id, requested_at);
CREATE INDEX monthly_membership_corrections_status_requested_at_idx
  ON monthly_membership_corrections(status, requested_at);
-- Only one correction per submission can wait for the SPC at a time.
CREATE UNIQUE INDEX monthly_membership_corrections_one_pending
  ON monthly_membership_corrections(submission_id) WHERE status = 'PENDING';
