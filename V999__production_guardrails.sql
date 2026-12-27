CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE OR REPLACE FUNCTION prevent_updated_at_regression()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
IF NEW.updated_at IS NOT NULL
AND OLD.updated_at IS NOT NULL
AND NEW.updated_at < OLD.updated_at THEN
RAISE EXCEPTION
'updated_at cannot move backwards';
END IF;

RETURN NEW;
END;
$$;

// STAGE 20 — PRODUCTION CERTIFICATION
