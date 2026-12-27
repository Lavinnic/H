-- Stage 38: Marketplace / Commerce Core

CREATE TABLE IF NOT EXISTS commerce_brand (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
brand_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_brand_tenant_key ON commerce_brand (tenant_id, brand_key);

CREATE TABLE IF NOT EXISTS commerce_category (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
category_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
parent_id UUID REFERENCES commerce_category(id),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_cat_tenant_key ON commerce_category (tenant_id, category_key);

CREATE TABLE IF NOT EXISTS commerce_product (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
product_key VARCHAR(120) NOT NULL,
display_name VARCHAR(500) NOT NULL,
description TEXT,
brand_id UUID REFERENCES commerce_brand(id),
category_id UUID REFERENCES commerce_category(id),
status VARCHAR(16) NOT NULL DEFAULT 'DRAFT',
attributes_json JSONB,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_com_prod_status CHECK (status IN ('DRAFT','ACTIVE','ARCHIVED','DELETED'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_prod_tenant_key ON commerce_product (tenant_id, product_key);
CREATE INDEX IF NOT EXISTS idx_com_prod_status ON commerce_product (tenant_id, status);
CREATE INDEX IF NOT EXISTS idx_com_prod_brand ON commerce_product (brand_id);
CREATE INDEX IF NOT EXISTS idx_com_prod_category ON commerce_product (category_id);

CREATE TABLE IF NOT EXISTS commerce_product_variant (
id UUID PRIMARY KEY,
product_id UUID NOT NULL REFERENCES commerce_product(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
sku VARCHAR(120) NOT NULL,
display_name VARCHAR(500) NOT NULL,
attributes_json JSONB,
weight_grams INTEGER,
active BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_var_product_sku ON commerce_product_variant (product_id, sku);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_var_sku ON commerce_product_variant (sku);

CREATE TABLE IF NOT EXISTS commerce_price_list (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
list_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
currency VARCHAR(3) NOT NULL,
region VARCHAR(40),
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_pl_tenant_key ON commerce_price_list (tenant_id, list_key);

CREATE TABLE IF NOT EXISTS commerce_price (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
variant_id UUID NOT NULL REFERENCES commerce_product_variant(id) ON DELETE CASCADE,
price_list_id UUID NOT NULL REFERENCES commerce_price_list(id) ON DELETE CASCADE,
currency VARCHAR(3) NOT NULL,
amount NUMERIC(24,8) NOT NULL,
compare_at_amount NUMERIC(24,8),
effective_from TIMESTAMPTZ NOT NULL,
effective_to TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_com_price_amount CHECK (amount >= 0),
CONSTRAINT chk_com_price_effective CHECK (effective_to IS NULL OR effective_to > effective_from)
);
CREATE INDEX IF NOT EXISTS idx_com_price_variant_list ON commerce_price (variant_id, price_list_id, effective_from DESC);

CREATE TABLE IF NOT EXISTS commerce_warehouse (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
warehouse_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
region VARCHAR(40),
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_wh_tenant_key ON commerce_warehouse (tenant_id, warehouse_key);

CREATE TABLE IF NOT EXISTS commerce_inventory (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
variant_id UUID NOT NULL REFERENCES commerce_product_variant(id) ON DELETE CASCADE,
warehouse_id UUID NOT NULL REFERENCES commerce_warehouse(id) ON DELETE CASCADE,
on_hand BIGINT NOT NULL DEFAULT 0,
reserved BIGINT NOT NULL DEFAULT 0,
safety_stock BIGINT NOT NULL DEFAULT 0,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_com_inv_nonneg CHECK (on_hand >= 0 AND reserved >= 0 AND safety_stock >= 0),
CONSTRAINT chk_com_inv_reserved_le_onhand CHECK (reserved <= on_hand)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_inv_variant_wh ON commerce_inventory (variant_id, warehouse_id);
CREATE INDEX IF NOT EXISTS idx_com_inv_tenant ON commerce_inventory (tenant_id);

CREATE TABLE IF NOT EXISTS commerce_stock_movement (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
variant_id UUID NOT NULL,
warehouse_id UUID NOT NULL,
movement_type VARCHAR(16) NOT NULL,
quantity BIGINT NOT NULL,
reference_type VARCHAR(80),
reference_id VARCHAR(120),
note VARCHAR(500),
occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_com_sm_type CHECK (movement_type IN ('RECEIVE','RESERVE','RELEASE','SHIP','ADJUST','RETURN'))
);
CREATE INDEX IF NOT EXISTS idx_com_sm_variant_time ON commerce_stock_movement (variant_id, occurred_at DESC);
CREATE INDEX IF NOT EXISTS idx_com_sm_reference ON commerce_stock_movement (reference_type, reference_id);

CREATE TABLE IF NOT EXISTS commerce_stock_reservation (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
variant_id UUID NOT NULL REFERENCES commerce_product_variant(id),
warehouse_id UUID NOT NULL REFERENCES commerce_warehouse(id),
cart_id UUID,
order_id UUID,
quantity BIGINT NOT NULL,
status VARCHAR(16) NOT NULL DEFAULT 'HELD',
expires_at TIMESTAMPTZ NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_com_sr_status CHECK (status IN ('HELD','RELEASED','SHIPPED','EXPIRED')),
CONSTRAINT chk_com_sr_qty CHECK (quantity > 0)
);
CREATE INDEX IF NOT EXISTS idx_com_sr_status_expires ON commerce_stock_reservation (status, expires_at);
CREATE INDEX IF NOT EXISTS idx_com_sr_cart ON commerce_stock_reservation (cart_id);

CREATE TABLE IF NOT EXISTS commerce_cart (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
customer_ref VARCHAR(120),
currency VARCHAR(3) NOT NULL,
status VARCHAR(16) NOT NULL DEFAULT 'OPEN',
expires_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_com_cart_status CHECK (status IN ('OPEN','CHECKED_OUT','ABANDONED','MERGED'))
);
CREATE INDEX IF NOT EXISTS idx_com_cart_tenant_customer ON commerce_cart (tenant_id, customer_ref);

CREATE TABLE IF NOT EXISTS commerce_cart_item (
id UUID PRIMARY KEY,
cart_id UUID NOT NULL REFERENCES commerce_cart(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
variant_id UUID NOT NULL REFERENCES commerce_product_variant(id),
quantity BIGINT NOT NULL,
unit_price NUMERIC(24,8) NOT NULL,
currency VARCHAR(3) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_com_ci_qty CHECK (quantity > 0),
CONSTRAINT chk_com_ci_price CHECK (unit_price >= 0)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_ci_cart_variant ON commerce_cart_item (cart_id, variant_id);

CREATE TABLE IF NOT EXISTS commerce_order (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
order_number VARCHAR(80) NOT NULL,
cart_id UUID,
customer_ref VARCHAR(120),
idempotency_key VARCHAR(200),
status VARCHAR(24) NOT NULL DEFAULT 'DRAFT',
currency VARCHAR(3) NOT NULL,
subtotal NUMERIC(24,8) NOT NULL DEFAULT 0,
tax_total NUMERIC(24,8) NOT NULL DEFAULT 0,
discount_total NUMERIC(24,8) NOT NULL DEFAULT 0,
shipping_total NUMERIC(24,8) NOT NULL DEFAULT 0,
total NUMERIC(24,8) NOT NULL DEFAULT 0,
placed_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_com_order_status CHECK (status IN ('DRAFT','PLACED','CONFIRMED','FULFILLING','SHIPPED','DELIVERED','CANCELLED','REFUNDED')),
CONSTRAINT chk_com_order_amounts CHECK (subtotal >= 0 AND tax_total >= 0 AND discount_total >= 0 AND shipping_total >= 0 AND total >= 0)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_order_tenant_number ON commerce_order (tenant_id, order_number);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_order_idempotency ON commerce_order (tenant_id, idempotency_key) WHERE idempotency_key IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_com_order_status ON commerce_order (tenant_id, status);

CREATE TABLE IF NOT EXISTS commerce_order_line (
id UUID PRIMARY KEY,
order_id UUID NOT NULL REFERENCES commerce_order(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
line_number INTEGER NOT NULL,
variant_id UUID NOT NULL,
sku VARCHAR(120) NOT NULL,
quantity BIGINT NOT NULL,
unit_price NUMERIC(24,8) NOT NULL,
line_subtotal NUMERIC(24,8) NOT NULL,
tax_amount NUMERIC(24,8) NOT NULL DEFAULT 0,
discount_amount NUMERIC(24,8) NOT NULL DEFAULT 0,
line_total NUMERIC(24,8) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_com_ol_qty CHECK (quantity > 0)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_ol_order_line ON commerce_order_line (order_id, line_number);

CREATE TABLE IF NOT EXISTS commerce_shipment (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
order_id UUID NOT NULL REFERENCES commerce_order(id) ON DELETE CASCADE,
carrier VARCHAR(120),
tracking_number VARCHAR(200),
status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
shipped_at TIMESTAMPTZ,
delivered_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_com_ship_status CHECK (status IN ('PENDING','LABEL_CREATED','IN_TRANSIT','DELIVERED','FAILED','RETURNED'))
);
CREATE INDEX IF NOT EXISTS idx_com_ship_order ON commerce_shipment (order_id);

CREATE TABLE IF NOT EXISTS commerce_coupon (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
code VARCHAR(120) NOT NULL,
discount_type VARCHAR(24) NOT NULL,
discount_value NUMERIC(24,8) NOT NULL,
currency VARCHAR(3),
max_redemptions BIGINT NOT NULL DEFAULT 0,
redeemed_count BIGINT NOT NULL DEFAULT 0,
per_customer_limit BIGINT NOT NULL DEFAULT 0,
starts_at TIMESTAMPTZ,
ends_at TIMESTAMPTZ,
status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_com_coupon_type CHECK (discount_type IN ('PERCENT','FIXED_AMOUNT')),
CONSTRAINT chk_com_coupon_status CHECK (status IN ('ACTIVE','DISABLED','EXPIRED')),
CONSTRAINT chk_com_coupon_redeem CHECK (redeemed_count >= 0 AND redeemed_count <= max_redemptions)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_com_coupon_tenant_code ON commerce_coupon (tenant_id, code);

-- RLS
DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY[
'commerce_brand','commerce_category','commerce_product','commerce_product_variant',
'commerce_price_list','commerce_price','commerce_warehouse','commerce_inventory',
'commerce_stock_movement','commerce_stock_reservation','commerce_cart','commerce_cart_item',
'commerce_order','commerce_order_line','commerce_shipment','commerce_coupon'
]) LOOP
EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = t AND policyname = t || '_tenant_isolation') THEN
EXECUTE format(
'CREATE POLICY %I ON %I USING (tenant_id = current_setting(''app.tenant_id'', true)) WITH CHECK (tenant_id = current_setting(''app.tenant_id'', true))',
t || '_tenant_isolation', t
);
END IF;
END LOOP;
END $$;
