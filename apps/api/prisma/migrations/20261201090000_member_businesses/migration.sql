-- Issue #274: businesses run by society members, kept apart from the
-- society's own businesses (society_businesses is unchanged). The member's
-- NIC is stored only encrypted; the last four characters are kept for lists.
CREATE TABLE member_businesses (
  id UUID NOT NULL,
  society_id UUID NOT NULL,
  name VARCHAR(150) NOT NULL,
  member_name VARCHAR(150) NOT NULL,
  member_nic_ciphertext TEXT NOT NULL,
  member_nic_last_four VARCHAR(4) NOT NULL,
  industry VARCHAR(40) NOT NULL,
  other_industry VARCHAR(150),
  products TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  other_product VARCHAR(150),
  description VARCHAR(500),
  status business_status NOT NULL DEFAULT 'OPERATING',
  closed_at TIMESTAMPTZ(3),
  version INTEGER NOT NULL DEFAULT 1,
  created_by_id VARCHAR(64) NOT NULL,
  created_by_name VARCHAR(150) NOT NULL,
  created_by_role VARCHAR(40),
  updated_by_name VARCHAR(150),
  updated_by_role VARCHAR(40),
  created_at TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT member_businesses_pkey PRIMARY KEY (id),
  CONSTRAINT member_businesses_society_id_fkey FOREIGN KEY (society_id)
    REFERENCES societies(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT member_businesses_other_industry
    CHECK ((industry = 'OTHER') = (other_industry IS NOT NULL)),
  CONSTRAINT member_businesses_closed_at
    CHECK ((status = 'CLOSED') = (closed_at IS NOT NULL))
);

CREATE INDEX member_businesses_society_id_idx ON member_businesses(society_id);
