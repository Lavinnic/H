-- Stage 39: Global Distributed Architecture

CREATE TABLE IF NOT EXISTS global_region (
id UUID PRIMARY KEY,
region_code VARCHAR(40) NOT NULL,
display_name VARCHAR(240) NOT NULL,
residency_class VARCHAR(24) NOT NULL,
primary_endpoint VARCHAR(500),
failover_region_code VARCHAR(40),
healthy BOOLEAN NOT NULL DEFAULT true,
read_only BOOLEAN NOT NULL DEFAULT false,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_global_region_residency CHECK (residency_class IN ('GLOBAL','EU','US','APAC','UK','CA','CH','RESTRICTED'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_global_region_code ON global_region (region_code);

CREATE TABLE IF NOT EXISTS global_availability_zone (
id UUID PRIMARY KEY,
region_id UUID NOT NULL REFERENCES global_region(id) ON DELETE CASCADE,
az_code VARCHAR(40) NOT NULL,
healthy BOOLEAN NOT NULL DEFAULT true,
weight INTEGER NOT NULL DEFAULT 100,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_global_az_region_code ON global_availability_zone (region_id, az_code);

CREATE TABLE IF NOT EXISTS global_tenant_region (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
home_region_code VARCHAR(40) NOT NULL,
allowed_read_regions_json JSONB,
failover_region_code VARCHAR(40),
strict_residency BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_gtr_tenant ON global_tenant_region (tenant_id);

CREATE TABLE IF NOT EXISTS global_replication_lag_sample (
id UUID PRIMARY KEY,
source_region VARCHAR(40) NOT NULL,
target_region VARCHAR(40) NOT NULL,
lag_seconds DOUBLE PRECISION NOT NULL,
observed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_grls_lag CHECK (lag_seconds >= 0)
);
CREATE INDEX IF NOT EXISTS idx_grls_source_target_time
ON global_replication_lag_sample (source_region, target_region, observed_at DESC);
