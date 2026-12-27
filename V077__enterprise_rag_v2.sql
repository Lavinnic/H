-- Stage 34: Enterprise Search / RAG 2.0 (PostgreSQL + pgvector)

CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS rag_document (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
external_id VARCHAR(200),
title VARCHAR(500),
source_uri VARCHAR(1000),
mime_type VARCHAR(120),
checksum VARCHAR(64) NOT NULL,
metadata_json JSONB,
acl_json JSONB,
version_number INTEGER NOT NULL DEFAULT 1,
freshness_at TIMESTAMPTZ,
deleted_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_ragdoc_tenant_external
ON rag_document (tenant_id, external_id) WHERE external_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_ragdoc_tenant ON rag_document (tenant_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_ragdoc_freshness ON rag_document (tenant_id, freshness_at DESC);

CREATE TABLE IF NOT EXISTS rag_chunk (
id UUID PRIMARY KEY,
document_id UUID NOT NULL REFERENCES rag_document(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
chunk_index INTEGER NOT NULL,
content TEXT NOT NULL,
token_count INTEGER,
metadata_json JSONB,
acl_json JSONB,
embedding_version INTEGER NOT NULL DEFAULT 1,
embedding VECTOR(1536),
lexical_tsv TSVECTOR,
deleted_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_ragchunk_index CHECK (chunk_index >= 0)
);
CREATE INDEX IF NOT EXISTS idx_ragchunk_doc ON rag_chunk (document_id, chunk_index);
CREATE INDEX IF NOT EXISTS idx_ragchunk_tenant ON rag_chunk (tenant_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_ragchunk_lexical ON rag_chunk USING GIN (lexical_tsv);
CREATE INDEX IF NOT EXISTS idx_ragchunk_embedding ON rag_chunk USING ivfflat (embedding vector_cosine_ops) WITH (lists = 200);

CREATE TABLE IF NOT EXISTS rag_embedding_version (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64),
version_number INTEGER NOT NULL,
model_key VARCHAR(120) NOT NULL,
dimensions INTEGER NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_ragev_version
ON rag_embedding_version (COALESCE(tenant_id, ''), version_number);

CREATE TABLE IF NOT EXISTS rag_ingestion_job (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
document_id UUID REFERENCES rag_document(id) ON DELETE CASCADE,
status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
attempt_count INTEGER NOT NULL DEFAULT 0,
max_attempts INTEGER NOT NULL DEFAULT 5,
last_error TEXT,
dead_lettered_at TIMESTAMPTZ,
scheduled_at TIMESTAMPTZ NOT NULL DEFAULT now(),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_ragij_status CHECK (status IN ('PENDING','RUNNING','SUCCEEDED','FAILED','DEAD_LETTER'))
);
CREATE INDEX IF NOT EXISTS idx_ragij_status ON rag_ingestion_job (status, scheduled_at) WHERE status IN ('PENDING','RUNNING');

CREATE TABLE IF NOT EXISTS rag_citation (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
query_id UUID NOT NULL,
chunk_id UUID NOT NULL REFERENCES rag_chunk(id) ON DELETE CASCADE,
document_id UUID NOT NULL REFERENCES rag_document(id),
score DOUBLE PRECISION NOT NULL,
rank INTEGER NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_ragcit_query ON rag_citation (tenant_id, query_id);

-- Trigger: maintain tsvector
CREATE OR REPLACE FUNCTION trg_ragchunk_tsv() RETURNS trigger AS $$
BEGIN
NEW.lexical_tsv := to_tsvector('simple', COALESCE(NEW.content, ''));
RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_ragchunk_tsv_bi ON rag_chunk;
CREATE TRIGGER trg_ragchunk_tsv_bi
BEFORE INSERT OR UPDATE ON rag_chunk
FOR EACH ROW EXECUTE FUNCTION trg_ragchunk_tsv();

-- RLS
DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY['rag_document','rag_chunk','rag_ingestion_job','rag_citation','rag_embedding_version']) LOOP
EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = t AND policyname = t || '_tenant_isolation') THEN
EXECUTE format(
'CREATE POLICY %I ON %I USING (tenant_id IS NULL OR tenant_id = current_setting(''app.tenant_id'', true)) WITH CHECK (tenant_id IS NULL OR tenant_id = current_setting(''app.tenant_id'', true))',
t || '_tenant_isolation', t
);
END IF;
END LOOP;
END $$;
