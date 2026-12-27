-- Baseline regions. Idempotent.

INSERT INTO global_region (id, region_code, display_name, residency_class, failover_region_code, healthy, read_only)
VALUES
(gen_random_uuid(), 'eu-west-1',   'Europe West 1',  'EU',  'eu-central-1', true, false),
(gen_random_uuid(), 'eu-central-1','Europe Central 1','EU', 'eu-west-1',    true, false),
(gen_random_uuid(), 'us-east-1',   'US East 1',     'US',  'us-west-2',    true, false),
(gen_random_uuid(), 'us-west-2',   'US West 2',     'US',  'us-east-1',    true, false),
(gen_random_uuid(), 'ap-southeast-1','AP Southeast 1','APAC','ap-northeast-1',true,false),
(gen_random_uuid(), 'ap-northeast-1','AP Northeast 1','APAC','ap-southeast-1',true,false)
ON CONFLICT (region_code) DO NOTHING;
