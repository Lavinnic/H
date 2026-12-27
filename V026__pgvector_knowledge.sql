// ============================================================

CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS knowledge_documents
(
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
title VARCHAR(500) NOT NULL,
source_type VARCHAR(100) NOT NULL,
source_uri TEXT,
content TEXT NOT NULL,
metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
checksum VARCHAR(128) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS knowledge_chunks
(
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
document_id UUID NOT NULL,
chunk_index INTEGER NOT NULL,
content TEXT NOT NULL,
embedding vector(1536) NOT NULL,
token_count INTEGER NOT NULL DEFAULT 0,
metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

CONSTRAINT fk_knowledge_chunk_document
FOREIGN KEY (document_id)
REFERENCES knowledge_documents(id)
ON DELETE CASCADE,

CONSTRAINT uk_knowledge_chunk_index
UNIQUE (
document_id,
chunk_index
)
);

CREATE INDEX IF NOT EXISTS idx_knowledge_document_tenant
ON knowledge_documents(tenant_id);

CREATE INDEX IF NOT EXISTS idx_knowledge_chunk_tenant
ON knowledge_chunks(tenant_id);

CREATE INDEX IF NOT EXISTS idx_knowledge_embedding_hnsw
ON knowledge_chunks
USING hnsw (
embedding vector_cosine_ops
);

ALTER TABLE knowledge_documents
ENABLE ROW LEVEL SECURITY;

ALTER TABLE knowledge_documents
FORCE ROW LEVEL SECURITY;

ALTER TABLE knowledge_chunks
ENABLE ROW LEVEL SECURITY;

ALTER TABLE knowledge_chunks
FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_knowledge_documents
ON knowledge_documents
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

CREATE POLICY tenant_isolation_knowledge_chunks
ON knowledge_chunks
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);


// ============================================================
