ALTER TABLE ai_agent_executions
ADD CONSTRAINT ck_ai_agent_execution_tenant_agent
CHECK (
tenant_id IS NOT NULL
);

ALTER TABLE ai_agent_tool_calls
ADD CONSTRAINT ck_ai_agent_tool_call_tenant_execution
CHECK (
tenant_id IS NOT NULL
);


CREATE OR REPLACE FUNCTION validate_ai_agent_tenant_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
agent_tenant UUID;
BEGIN

SELECT tenant_id
INTO agent_tenant
FROM ai_agents
WHERE id = NEW.agent_id;

IF agent_tenant IS NULL THEN
RAISE EXCEPTION
'AI agent does not exist: %',
NEW.agent_id;
END IF;

IF agent_tenant <> NEW.tenant_id THEN
RAISE EXCEPTION
'AI agent tenant mismatch';
END IF;

RETURN NEW;
END;
$$;


DROP TRIGGER IF EXISTS
trg_validate_ai_agent_tenant_integrity
ON ai_agent_executions;

CREATE TRIGGER
trg_validate_ai_agent_tenant_integrity
BEFORE INSERT OR UPDATE
ON ai_agent_executions
FOR EACH ROW
EXECUTE FUNCTION
validate_ai_agent_tenant_integrity();


CREATE OR REPLACE FUNCTION
validate_ai_tool_call_tenant_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
execution_tenant UUID;
BEGIN

SELECT tenant_id
INTO execution_tenant
FROM ai_agent_executions
WHERE id = NEW.execution_id;

IF execution_tenant IS NULL THEN
RAISE EXCEPTION
'AI execution does not exist: %',
NEW.execution_id;
END IF;

IF execution_tenant <> NEW.tenant_id THEN
RAISE EXCEPTION
'AI tool call tenant mismatch';
END IF;

RETURN NEW;
END;
$$;


DROP TRIGGER IF EXISTS
trg_validate_ai_tool_call_tenant_integrity
ON ai_agent_tool_calls;

CREATE TRIGGER
trg_validate_ai_tool_call_tenant_integrity
BEFORE INSERT OR UPDATE
ON ai_agent_tool_calls
FOR EACH ROW
EXECUTE FUNCTION
validate_ai_tool_call_tenant_integrity();
