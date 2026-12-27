// ============================================================

CREATE OR REPLACE FUNCTION cleanup_expired_idempotency_records()
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
deleted_count BIGINT;
BEGIN

DELETE FROM idempotency_records
WHERE expires_at < CURRENT_TIMESTAMP;

GET DIAGNOSTICS deleted_count = ROW_COUNT;

RETURN deleted_count;
END;
$$;


// ============================================================
