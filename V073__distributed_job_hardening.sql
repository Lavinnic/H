ALTER TABLE distributed_jobs
ADD COLUMN IF NOT EXISTS
last_error_code VARCHAR(100);

ALTER TABLE distributed_jobs
ADD COLUMN IF NOT EXISTS
last_error_message VARCHAR(2000);

ALTER TABLE distributed_jobs
ADD COLUMN IF NOT EXISTS
completed_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS
idx_distributed_jobs_dead
ON distributed_jobs (
tenant_id,
status,
updated_at
)
WHERE status = 'DEAD';


CREATE OR REPLACE FUNCTION
validate_distributed_job_lease()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

IF NEW.claimed_by IS NULL
AND NEW.lease_expires_at IS NOT NULL THEN

RAISE EXCEPTION
'lease_expires_at requires claimed_by';
END IF;

IF NEW.claimed_by IS NOT NULL
AND NEW.lease_expires_at IS NULL THEN

RAISE EXCEPTION
'claimed_by requires lease_expires_at';
END IF;

IF NEW.attempt_count < 0 THEN
RAISE EXCEPTION
'attempt_count cannot be negative';
END IF;

IF NEW.max_attempts < 1
OR NEW.max_attempts > 100 THEN

RAISE EXCEPTION
'max_attempts outside allowed range';
END IF;

RETURN NEW;
END;
$$;


DROP TRIGGER IF EXISTS
trg_validate_distributed_job_lease
ON distributed_jobs;

CREATE TRIGGER
trg_validate_distributed_job_lease
BEFORE INSERT OR UPDATE
ON distributed_jobs
FOR EACH ROW
EXECUTE FUNCTION
validate_distributed_job_lease();
