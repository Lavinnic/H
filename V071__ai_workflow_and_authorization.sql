CREATE TABLE IF NOT EXISTS ai_workflow_states (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
execution_id UUID NOT NULL,
state VARCHAR(32) NOT NULL,
sequence_number BIGINT NOT NULL DEFAULT 0,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT uk_ai_workflow_state_execution
UNIQUE (
tenant_id,
execution_id
),

CONSTRAINT fk_ai_workflow_state_execution
FOREIGN KEY (execution_id)
REFERENCES ai_agent_executions(id)
ON DELETE RESTRICT,

CONSTRAINT ck_ai_workflow_state
CHECK (
state IN (
'CREATED',
'QUEUED',
'RUNNING',
'WAITING_MODEL',
'WAITING_TOOL',
'WAITING_AUTHORIZATION',
'COMPLETED',
'FAILED',
'CANCELLED',
'TIMED_OUT'
)
),

CONSTRAINT ck_ai_workflow_sequence
CHECK (sequence_number >= 0)
);

CREATE INDEX IF NOT EXISTS
idx_ai_workflow_state_status
ON ai_workflow_states (
tenant_id,
state,
updated_at
);


CREATE TABLE IF NOT EXISTS ai_action_authorizations (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
execution_id UUID NOT NULL,
tool_name VARCHAR(160) NOT NULL,
request_hash VARCHAR(128) NOT NULL,
decision VARCHAR(16) NOT NULL,
requested_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
expires_at TIMESTAMPTZ NOT NULL,
decided_at TIMESTAMPTZ,
decided_by UUID,
arguments JSONB NOT NULL,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT uk_ai_action_authorization_request
UNIQUE (
tenant_id,
execution_id,
request_hash
),

CONSTRAINT fk_ai_action_authorization_execution
FOREIGN KEY (execution_id)
REFERENCES ai_agent_executions(id)
ON DELETE RESTRICT,

CONSTRAINT ck_ai_action_authorization_decision
CHECK (
decision IN (
'PENDING',
'APPROVED',
'DENIED',
'EXPIRED',
'REVOKED'
)
)
);

CREATE INDEX IF NOT EXISTS
idx_ai_action_authorization_status
ON ai_action_authorizations (
tenant_id,
decision,
expires_at
);


ALTER TABLE ai_workflow_states
ENABLE ROW LEVEL SECURITY;

ALTER TABLE ai_workflow_states
FORCE ROW LEVEL SECURITY;

ALTER TABLE ai_action_authorizations
ENABLE ROW LEVEL SECURITY;

ALTER TABLE ai_action_authorizations
FORCE ROW LEVEL SECURITY;


DROP POLICY IF EXISTS
ai_workflow_state_tenant_isolation
ON ai_workflow_states;

CREATE POLICY
ai_workflow_state_tenant_isolation
ON ai_workflow_states
USING (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
)
WITH CHECK (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
);


DROP POLICY IF EXISTS
ai_action_authorization_tenant_isolation
ON ai_action_authorizations;

CREATE POLICY
ai_action_authorization_tenant_isolation
ON ai_action_authorizations
USING (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
)
WITH CHECK (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
);

package com.lumi.ai.agent.authorization;

import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

@Component
public class AuthorizationExpirationJob {

private final ActionAuthorizationRepository repository;

public AuthorizationExpirationJob(
ActionAuthorizationRepository repository) {

this.repository = repository;
}

@Scheduled(
fixedDelayString =
"${lumi.ai.agent.authorization.expiration-scan-ms:30000}"
)
@Transactional
public void expire() {

List<ActionAuthorization> pending =
repository.findAll()
.stream()
.filter(a ->
a.getDecision() ==
AuthorizationDecision.PENDING
)
.filter(a ->
!a.getExpiresAt()
.isAfter(Instant.now())
)
.limit(500)
.toList();

pending.forEach(
ActionAuthorization::expire
);
}
}

lumi:
ai:
agent:
authorization:
enabled: true
default-ttl-ms: 120000
expiration-scan-ms: 30000
require-human-approval-for:
- CREATE_ORDER
- UPDATE_ORDER
- CREATE_PAYMENT
- ISSUE_REFUND
- SEND_MESSAGE

// STAGE 29 — BEGIN
// DISTRIBUTED AI JOB ORCHESTRATION / DURABLE QUEUES / PRIORITY SCHEDULING

package com.lumi.ai.orchestration.queue;

public enum JobPriority {
CRITICAL,
HIGH,
NORMAL,
LOW,
BULK
}

package com.lumi.ai.orchestration.queue;

public enum JobStatus {
PENDING,
CLAIMED,
RUNNING,
SUCCEEDED,
FAILED,
RETRYING,
DEAD,
CANCELLED
}

package com.lumi.ai.orchestration.queue;

public enum JobType {
AI_AGENT_EXECUTION,
AI_MODEL_CALL,
AI_TOOL_EXECUTION,
KNOWLEDGE_REINDEX,
EMBEDDING_GENERATION,
BILLING_METERING,
FINANCIAL_RECONCILIATION,
NOTIFICATION
}

package com.lumi.ai.orchestration.queue;

import jakarta.persistence.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(
name = "distributed_jobs",
indexes = {
@Index(
name = "idx_distributed_jobs_claim",
columnList =
"status,priority,next_attempt_at,created_at"
),
@Index(
name = "idx_distributed_jobs_tenant",
columnList =
"tenant_id,status,created_at"
)
}
)
public class DistributedJob {

@Id
@GeneratedValue(strategy = GenerationType.UUID)
private UUID id;

@Column(
name = "tenant_id",
nullable = false,
updatable = false
)
private UUID tenantId;

@Enumerated(EnumType.STRING)
@Column(
name = "job_type",
nullable = false,
length = 48,
updatable = false
)
private JobType jobType;

@Enumerated(EnumType.STRING)
@Column(
nullable = false,
length = 16
)
private JobPriority priority;

@Enumerated(EnumType.STRING)
@Column(
nullable = false,
length = 16
)
private JobStatus status;

@Column(
name = "payload",
nullable = false,
columnDefinition = "jsonb"
)
private String payload;

@Column(
name = "attempt_count",
nullable = false
)
private int attemptCount;

@Column(
name = "max_attempts",
nullable = false
)
private int maxAttempts;

@Column(
name = "next_attempt_at",
nullable = false
)
private Instant nextAttemptAt;

@Column(
name = "claimed_by"
)
private UUID claimedBy;

@Column(
name = "lease_expires_at"
)
private Instant leaseExpiresAt;

@Column(
name = "created_at",
nullable = false,
updatable = false
)
private Instant createdAt;

@Column(
name = "updated_at",
nullable = false
)
private Instant updatedAt;

@Version
@Column(nullable = false)
private long version;

protected DistributedJob() {
}

public DistributedJob(
UUID tenantId,
JobType jobType,
JobPriority priority,
String payload,
int maxAttempts) {

this.tenantId = tenantId;
this.jobType = jobType;
this.priority = priority;
this.payload = payload;
this.maxAttempts = maxAttempts;
this.attemptCount = 0;
this.status = JobStatus.PENDING;
this.createdAt = Instant.now();
this.updatedAt = this.createdAt;
this.nextAttemptAt = this.createdAt;
}

public UUID getId() {
return id;
}

public UUID getTenantId() {
return tenantId;
}

public JobType getJobType() {
return jobType;
}

public JobPriority getPriority() {
return priority;
}

public JobStatus getStatus() {
return status;
}

public String getPayload() {
return payload;
}

public int getAttemptCount() {
return attemptCount;
}

public int getMaxAttempts() {
return maxAttempts;
}

public Instant getNextAttemptAt() {
return nextAttemptAt;
}

public UUID getClaimedBy() {
return claimedBy;
}

public Instant getLeaseExpiresAt() {
return leaseExpiresAt;
}

public Instant getCreatedAt() {
return createdAt;
}

public Instant getUpdatedAt() {
return updatedAt;
}

public long getVersion() {
return version;
}
}
