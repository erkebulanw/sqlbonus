
CREATE SCHEMA IF NOT EXISTS kazfinance;
SET search_path = kazfinance, public;
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE kazfinance.customers (
    customer_id    BIGSERIAL PRIMARY KEY,
    iin            VARCHAR(12) UNIQUE NOT NULL,
    full_name      TEXT NOT NULL,
    phone          VARCHAR(20),
    email          TEXT,
    status         VARCHAR(10) NOT NULL DEFAULT 'active',
    created_at     TIMESTAMP WITH TIME ZONE DEFAULT now(),
    daily_limit_kzt NUMERIC(20,2) NOT NULL DEFAULT 1000000.00
);

CREATE TABLE kazfinance.accounts (
    account_id     BIGSERIAL PRIMARY KEY,
    customer_id    BIGINT NOT NULL REFERENCES kazfinance.customers(customer_id) ON DELETE CASCADE,
    account_number VARCHAR(34) UNIQUE NOT NULL,
    currency       VARCHAR(3) NOT NULL CHECK (currency IN ('KZT','USD','EUR','RUB')),
    balance        NUMERIC(20,2) NOT NULL DEFAULT 0,
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    opened_at      TIMESTAMP WITH TIME ZONE DEFAULT now(),
    closed_at      TIMESTAMP WITH TIME ZONE
);

CREATE TABLE kazfinance.transactions (
    transaction_id BIGSERIAL PRIMARY KEY,
    from_account_id BIGINT REFERENCES kazfinance.accounts(account_id),
    to_account_id   BIGINT REFERENCES kazfinance.accounts(account_id),
    amount          NUMERIC(20,2) NOT NULL,
    currency        VARCHAR(3) NOT NULL CHECK (currency IN ('KZT','USD','EUR','RUB')),
    exchange_rate   NUMERIC(30,8),
    amount_kzt      NUMERIC(30,2),
    type            VARCHAR(20) NOT NULL CHECK (type IN ('transfer','deposit','withdrawal','salary')),
    status          VARCHAR(10) NOT NULL DEFAULT 'pending',
    created_at      TIMESTAMP WITH TIME ZONE DEFAULT now(),
    completed_at    TIMESTAMP WITH TIME ZONE,
    description     TEXT
);

CREATE TABLE kazfinance.exchange_rates (
    rate_id    BIGSERIAL PRIMARY KEY,
    from_currency VARCHAR(3) NOT NULL,
    to_currency   VARCHAR(3) NOT NULL,
    rate          NUMERIC(30,8) NOT NULL,
    valid_from    TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
    valid_to      TIMESTAMP WITH TIME ZONE
);

CREATE INDEX idx_exchange_rates_pair_valid ON kazfinance.exchange_rates(from_currency, to_currency, valid_from DESC);

CREATE TABLE kazfinance.audit_log (
    log_id BIGSERIAL PRIMARY KEY,
    table_name TEXT NOT NULL,
    record_id  TEXT,
    action     VARCHAR(6) NOT NULL,
    old_values JSONB,
    new_values JSONB,
    changed_by TEXT,
    changed_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
    ip_address TEXT
);

CREATE OR REPLACE FUNCTION kazfinance.fn_audit_trigger() RETURNS TRIGGER AS $$
DECLARE
    _old JSONB;
    _new JSONB;
BEGIN
    IF TG_OP = 'INSERT' THEN
        _old := NULL;
        _new := to_jsonb(NEW);
        INSERT INTO kazfinance.audit_log(table_name, record_id, action, old_values, new_values, changed_by, changed_at)
        VALUES (TG_TABLE_NAME, COALESCE(NEW.id::text, NEW.customer_id::text, NEW.account_id::text, NEW.transaction_id::text), 'INSERT', _old, _new, current_user, now());
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        _old := to_jsonb(OLD);
        _new := to_jsonb(NEW);
        INSERT INTO kazfinance.audit_log(table_name, record_id, action, old_values, new_values, changed_by, changed_at)
        VALUES (TG_TABLE_NAME, COALESCE(NEW.id::text, NEW.customer_id::text, NEW.account_id::text, NEW.transaction_id::text), 'UPDATE', _old, _new, current_user, now());
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        _old := to_jsonb(OLD);
        _new := NULL;
        INSERT INTO kazfinance.audit_log(table_name, record_id, action, old_values, new_values, changed_by, changed_at)
        VALUES (TG_TABLE_NAME, COALESCE(OLD.id::text, OLD.customer_id::text, OLD.account_id::text, OLD.transaction_id::text), 'DELETE', _old, _new, current_user, now());
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER audit_customers AFTER INSERT OR UPDATE OR DELETE ON kazfinance.customers
    FOR EACH ROW EXECUTE FUNCTION kazfinance.fn_audit_trigger();

CREATE TRIGGER audit_accounts AFTER INSERT OR UPDATE OR DELETE ON kazfinance.accounts
    FOR EACH ROW EXECUTE FUNCTION kazfinance.fn_audit_trigger();

CREATE TRIGGER audit_transactions AFTER INSERT OR UPDATE OR DELETE ON kazfinance.transactions
    FOR EACH ROW EXECUTE FUNCTION kazfinance.fn_audit_trigger();

INSERT INTO kazfinance.customers (iin, full_name, phone, email, status, daily_limit_kzt, created_at)
VALUES
('880123456789', 'Aidar Zhan', '77010000001', 'aidar@example.com', 'active', 2000000, now()-interval '100 days'),
('880223456789', 'Dinara S', '77010000002', 'dinara@example.com', 'active', 10000000, now()-interval '90 days'),
('880323456789', 'Erlan T', '77010000003', 'erlan@example.com', 'blocked', 500000, now()-interval '80 days'),
('880423456789', 'Gulnar K', '77010000004', 'gulnar@example.com', 'active', 1500000, now()-interval '70 days'),
('880523456789', 'Bektas N', '77010000005', 'bektas@example.com', 'frozen', 1000000, now()-interval '60 days'),
('880623456789', 'Zhanerke A', '77010000006', 'zhanerke@example.com', 'active', 5000000, now()-interval '50 days'),
('880723456789', 'Yerkebulan E', '77010000007', 'yerkebulan@example.com', 'active', 3000000, now()-interval '40 days'),
('880823456789', 'Saule M', '77010000008', 'saule@example.com', 'active', 1200000, now()-interval '30 days'),
('880923456789', 'Almaz S', '77010000009', 'almaz@example.com', 'active', 2000000, now()-interval '20 days'),
('881023456789', 'Nurgul D', '77010000010', 'nurgul@example.com', 'active', 800000, now()-interval '10 days');

INSERT INTO kazfinance.accounts (customer_id, account_number, currency, balance, is_active, opened_at)
VALUES
(1, 'KZ01AIDAR0000000000001', 'KZT', 5000000.00, TRUE, now()-interval '90 days'),
(1, 'KZ01AIDAR0000000000002', 'USD', 2000.00, TRUE, now()-interval '90 days'),
(2, 'KZ01DINARA0000000000001', 'KZT', 12000000.00, TRUE, now()-interval '80 days'),
(3, 'KZ01ERLAN0000000000001', 'KZT', 100000.00, TRUE, now()-interval '70 days'),
(4, 'KZ01GULNAR000000000001', 'EUR', 800.00, TRUE, now()-interval '60 days'),
(5, 'KZ01BEKTAS0000000001', 'KZT', 300000.00, FALSE, now()-interval '50 days'),
(6, 'KZ01ZHANERK000000001', 'RUB', 150000.00, TRUE, now()-interval '40 days'),
(7, 'KZ01YERK0000000000001', 'KZT', 2500000.00, TRUE, now()-interval '30 days'),
(8, 'KZ01SAULE000000000001', 'USD', 500.00, TRUE, now()-interval '20 days'),
(9, 'KZ01ALMAZ0000000000001', 'KZT', 1000000.00, TRUE, now()-interval '10 days'),
(10, 'KZ01NURGUL000000000001', 'KZT', 20000.00, TRUE, now()-interval '5 days');

INSERT INTO kazfinance.exchange_rates (from_currency, to_currency, rate, valid_from, valid_to) VALUES
('USD','KZT', 470.00, now()-interval '30 days', null),
('EUR','KZT', 510.00, now()-interval '30 days', null),
('RUB','KZT', 5.50, now()-interval '30 days', null),
('KZT','KZT', 1, now()-interval '365 days', null),
('USD','EUR', 0.92, now()-interval '30 days', null),
('EUR','USD', 1.08, now()-interval '30 days', null),
('USD','RUB', 85.00, now()-interval '30 days', null),
('RUB','USD', 0.01176, now()-interval '30 days', null),
('EUR','RUB', 92.0, now()-interval '30 days', null),
('RUB','EUR', 0.01087, now()-interval '30 days', null);

INSERT INTO kazfinance.transactions (from_account_id, to_account_id, amount, currency, exchange_rate, amount_kzt, type, status, created_at, completed_at, description)
VALUES
(1, 3, 100000.00, 'KZT', 1, 100000.00, 'transfer', 'completed', now()-interval '3 days', now()-interval '3 days', 'Payment A->Erlan'),
(2, 4, 200.00, 'USD', 470, 94000.00, 'transfer', 'completed', now()-interval '20 days', now()-interval '20 days', 'USD to EUR conversion test'),
(7, 1, 500000.00, 'KZT', 1, 500000.00, 'transfer', 'completed', now()-interval '1 day', now()-interval '1 day', 'salary bonus'),
(9, NULL, 100000.00, 'KZT', 1, 100000.00, 'withdrawal', 'completed', now()-interval '10 days', now()-interval '10 days', 'ATM withdrawal'),
(NULL, 8, 300.00, 'USD', 470, 141000.00, 'deposit', 'completed', now()-interval '5 days', now()-interval '5 days', 'cash deposit'),
(1, 2, 50.00, 'USD', 470, 23500.00, 'transfer', 'completed', now()-interval '2 days', now()-interval '2 days', 'small usd transfer'),
(7, 2, 100000.00, 'KZT', 1, 100000.00, 'transfer', 'completed', now()-interval '3 hours', now()-interval '3 hours', 'recent transfer'),
(1, 7, 700000.00, 'KZT', 1, 700000.00, 'transfer', 'completed', now()-interval '4 hours', now()-interval '4 hours', 'big payment'),
(4, 7, 400.00, 'EUR', 510, 204000.00, 'transfer', 'completed', now()-interval '40 minutes', now()-interval '40 minutes', 'EUR transfer'),
(2, 7, 5.00, 'USD', 470, 2350.00, 'transfer', 'completed', now()-interval '30 minutes', now()-interval '30 minutes', 'tiny transfer');

CREATE UNIQUE INDEX idx_accounts_account_number ON kazfinance.accounts(account_number);
CREATE INDEX idx_accounts_customer_currency ON kazfinance.accounts(customer_id, currency);
CREATE INDEX idx_accounts_active_partial ON kazfinance.accounts(account_number) WHERE is_active = TRUE;
CREATE INDEX idx_customers_lower_email ON kazfinance.customers (lower(email));
CREATE INDEX idx_audit_log_old_new_gin ON kazfinance.audit_log USING GIN ((old_values) jsonb_path_ops, (new_values) jsonb_path_ops);
CREATE INDEX idx_customers_iin_hash ON kazfinance.customers USING hash(iin);
CREATE INDEX idx_transactions_from_created_covering ON kazfinance.transactions (from_account_id, created_at) INCLUDE (status, amount_kzt);

CREATE OR REPLACE FUNCTION kazfinance.get_rate_to_kzt(from_curr VARCHAR)
RETURNS NUMERIC(30,8) LANGUAGE sql STABLE AS $$
    SELECT rate FROM kazfinance.exchange_rates
    WHERE from_currency = from_curr AND to_currency = 'KZT' AND (valid_to IS NULL OR valid_to > now())
    ORDER BY valid_from DESC LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION kazfinance.convert_to_kzt(amount NUMERIC, from_curr VARCHAR)
RETURNS TABLE(rate NUMERIC, amount_kzt NUMERIC) LANGUAGE plpgsql STABLE AS $$
BEGIN
    SELECT rate INTO rate FROM kazfinance.exchange_rates
      WHERE from_currency = from_curr AND to_currency = 'KZT' AND (valid_to IS NULL OR valid_to > now())
      ORDER BY valid_from DESC LIMIT 1;
    IF rate IS NULL THEN
        RAISE EXCEPTION 'No exchange rate available from % to KZT' USING ERRCODE = 'P0001';
    END IF;
    amount_kzt := ROUND(amount * rate, 2);
    RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION kazfinance.process_transfer(
    p_from_account_number TEXT,
    p_to_account_number   TEXT,
    p_amount              NUMERIC,
    p_currency            VARCHAR,
    p_description         TEXT
) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE
    v_from_account RECORD;
    v_to_account   RECORD;
    v_rate NUMERIC;
    v_amount_kzt NUMERIC;
    v_daily_sum NUMERIC := 0;
    v_tx_id BIGINT;
    v_cust_status TEXT;
BEGIN
    IF p_amount <= 0 THEN
        RETURN jsonb_build_object('success', false, 'code', 'INVALID_AMOUNT', 'message', 'Amount must be > 0');
    END IF;

    SELECT * INTO v_from_account FROM kazfinance.accounts WHERE account_number = p_from_account_number FOR UPDATE;
    IF NOT FOUND THEN
        INSERT INTO kazfinance.audit_log(table_name, record_id, action, old_values, new_values, changed_by, changed_at, ip_address)
        VALUES ('accounts', p_from_account_number, 'SELECT_FAILED', NULL, to_jsonb(json_build_object('attempt','from account not found')), current_user, now(), inet_client_addr());
        RETURN jsonb_build_object('success', false, 'code', 'FROM_NOT_FOUND', 'message', 'From account not found');
    END IF;

    SELECT * INTO v_to_account FROM kazfinance.accounts WHERE account_number = p_to_account_number FOR UPDATE;
    IF NOT FOUND THEN
        INSERT INTO kazfinance.audit_log(table_name, record_id, action, old_values, new_values, changed_by, changed_at, ip_address)
        VALUES ('accounts', p_to_account_number, 'SELECT_FAILED', NULL, to_jsonb(json_build_object('attempt','to account not found')), current_user, now(), inet_client_addr());
        RETURN jsonb_build_object('success', false, 'code', 'TO_NOT_FOUND', 'message', 'To account not found');
    END IF;

    IF NOT v_from_account.is_active THEN
        RETURN jsonb_build_object('success', false, 'code', 'FROM_INACTIVE', 'message', 'Sender account is not active');
    END IF;
    IF NOT v_to_account.is_active THEN
        RETURN jsonb_build_object('success', false, 'code', 'TO_INACTIVE', 'message', 'Recipient account is not active');
    END IF;

    SELECT status INTO v_cust_status FROM kazfinance.customers WHERE customer_id = v_from_account.customer_id;
    IF v_cust_status IS NULL THEN
        RETURN jsonb_build_object('success', false, 'code', 'CUST_NOT_FOUND', 'message', 'Sender customer not found');
    END IF;
    IF v_cust_status <> 'active' THEN
        RETURN jsonb_build_object('success', false, 'code', 'CUST_NOT_ACTIVE', 'message', 'Sender customer status not active');
    END IF;

    SELECT rate, ROUND(p_amount * rate, 2) INTO v_rate, v_amount_kzt
      FROM kazfinance.exchange_rates
      WHERE from_currency = p_currency AND to_currency = 'KZT' AND (valid_to IS NULL OR valid_to > now())
      ORDER BY valid_from DESC LIMIT 1;
    IF v_rate IS NULL THEN
        RETURN jsonb_build_object('success', false, 'code', 'RATE_NOT_FOUND', 'message', 'No exchange rate to KZT for currency ' || p_currency);
    END IF;

    SELECT COALESCE(SUM(t.amount_kzt),0) INTO v_daily_sum
    FROM kazfinance.transactions t
    JOIN kazfinance.accounts a ON (t.from_account_id = a.account_id)
    WHERE a.customer_id = v_from_account.customer_id
      AND t.created_at::date = current_date
      AND t.status IN ('pending','completed');

    IF v_daily_sum + v_amount_kzt > (SELECT daily_limit_kzt FROM kazfinance.customers WHERE customer_id = v_from_account.customer_id) THEN
        INSERT INTO kazfinance.audit_log(table_name, record_id, action, old_values, new_values, changed_by, changed_at, ip_address)
        VALUES ('transactions', NULL, 'FAILED_LIMIT', to_jsonb(json_build_object('daily_sum', v_daily_sum)), to_jsonb(json_build_object('attempt_amount_kzt', v_amount_kzt)), current_user, now(), inet_client_addr());
        RETURN jsonb_build_object('success', false, 'code', 'DAILY_LIMIT_EXCEEDED', 'message', 'Daily limit exceeded');
    END IF;

    IF v_from_account.currency = p_currency THEN
        IF v_from_account.balance < p_amount THEN
            RETURN jsonb_build_object('success', false, 'code', 'INSUFFICIENT_FUNDS', 'message', 'Insufficient funds in source account');
        END IF;
    ELSE
        DECLARE
            rate_p_to_src NUMERIC;
            amount_in_src NUMERIC;
        BEGIN
            SELECT rate INTO rate_p_to_src FROM kazfinance.exchange_rates
              WHERE from_currency = p_currency AND to_currency = v_from_account.currency AND (valid_to IS NULL OR valid_to > now())
              ORDER BY valid_from DESC LIMIT 1;
            IF rate_p_to_src IS NULL THEN
                RETURN jsonb_build_object('success', false, 'code', 'RATE_NOT_FOUND_SRC', 'message', 'Conversion rate between requested currency and source currency not found');
            END IF;
            amount_in_src := ROUND(p_amount * rate_p_to_src, 2);
            IF v_from_account.balance < amount_in_src THEN
                RETURN jsonb_build_object('success', false, 'code', 'INSUFFICIENT_FUNDS', 'message', 'Insufficient funds after currency conversion');
            END IF;
        END;
    END IF;

    INSERT INTO kazfinance.transactions (from_account_id, to_account_id, amount, currency, exchange_rate, amount_kzt, type, status, created_at, description)
    VALUES (v_from_account.account_id, v_to_account.account_id, p_amount, p_currency, v_rate, v_amount_kzt, 'transfer', 'pending', now(), p_description)
    RETURNING transaction_id INTO v_tx_id;

    SAVEPOINT sp_after_insert;

    BEGIN
        IF v_from_account.currency = p_currency THEN
            UPDATE kazfinance.accounts SET balance = balance - p_amount WHERE account_id = v_from_account.account_id;
        ELSE
            DECLARE
                rate_p_to_src2 NUMERIC;
                amount_in_src2 NUMERIC;
            BEGIN
                SELECT rate INTO rate_p_to_src2 FROM kazfinance.exchange_rates
                  WHERE from_currency = p_currency AND to_currency = v_from_account.currency AND (valid_to IS NULL OR valid_to > now())
                  ORDER BY valid_from DESC LIMIT 1;
                IF rate_p_to_src2 IS NULL THEN
                    ROLLBACK TO SAVEPOINT sp_after_insert;
                    UPDATE kazfinance.transactions SET status = 'failed', completed_at = now() WHERE transaction_id = v_tx_id;
                    RETURN jsonb_build_object('success', false, 'code', 'RATE_CONVERSION_FAIL', 'message', 'Rate conversion failed during debit');
                END IF;
                amount_in_src2 := ROUND(p_amount * rate_p_to_src2, 2);
                UPDATE kazfinance.accounts SET balance = balance - amount_in_src2 WHERE account_id = v_from_account.account_id;
            END;
        END IF;

        IF v_to_account.currency = p_currency THEN
            UPDATE kazfinance.accounts SET balance = balance + p_amount WHERE account_id = v_to_account.account_id;
        ELSE
            DECLARE
                rate_p_to_dest NUMERIC;
                amount_in_dest NUMERIC;
            BEGIN
                SELECT rate INTO rate_p_to_dest FROM kazfinance.exchange_rates
                  WHERE from_currency = p_currency AND to_currency = v_to_account.currency AND (valid_to IS NULL OR valid_to > now())
                  ORDER BY valid_from DESC LIMIT 1;
                IF rate_p_to_dest IS NULL THEN
                    ROLLBACK TO SAVEPOINT sp_after_insert;
                    UPDATE kazfinance.transactions SET status = 'failed', completed_at = now() WHERE transaction_id = v_tx_id;
                    RETURN jsonb_build_object('success', false, 'code', 'RATE_CONVERT_DEST', 'message', 'Rate conversion to destination currency failed');
                END IF;
                amount_in_dest := ROUND(p_amount * rate_p_to_dest, 2);
                UPDATE kazfinance.accounts SET balance = balance + amount_in_dest WHERE account_id = v_to_account.account_id;
            END;
        END IF;

        UPDATE kazfinance.transactions SET status = 'completed', completed_at = now() WHERE transaction_id = v_tx_id;

        INSERT INTO kazfinance.audit_log(table_name, record_id, action, old_values, new_values, changed_by, changed_at, ip_address)
        VALUES ('transactions', v_tx_id::text, 'INSERT', NULL, to_jsonb((SELECT t FROM (SELECT * FROM kazfinance.transactions WHERE transaction_id = v_tx_id) t)), current_user, now(), inet_client_addr());

        RETURN jsonb_build_object('success', true, 'code', 'OK', 'message', 'Transfer completed', 'transaction_id', v_tx_id);

    EXCEPTION WHEN OTHERS THEN
        ROLLBACK TO SAVEPOINT sp_after_insert;
        UPDATE kazfinance.transactions SET status = 'failed', completed_at = now() WHERE transaction_id = v_tx_id;
        INSERT INTO kazfinance.audit_log(table_name, record_id, action, old_values, new_values, changed_by, changed_at, ip_address)
        VALUES ('transactions', v_tx_id::text, 'FAILED', NULL, to_jsonb(json_build_object('error', SQLERRM)), current_user, now(), inet_client_addr());
        RETURN jsonb_build_object('success', false, 'code', 'EXCEPTION', 'message', SQLERRM, 'transaction_id', v_tx_id);
    END;

END;
$$;

CREATE OR REPLACE VIEW kazfinance.customer_balance_summary AS
SELECT
    c.customer_id,
    c.full_name,
    c.iin,
    c.email,
    c.daily_limit_kzt,
    a.account_id,
    a.account_number,
    a.currency AS account_currency,
    a.balance AS account_balance,
    (SELECT rate FROM kazfinance.exchange_rates er WHERE er.from_currency = a.currency AND er.to_currency = 'KZT' AND (er.valid_to IS NULL OR er.valid_to > now()) ORDER BY er.valid_from DESC LIMIT 1) AS rate_to_kzt,
    ROUND(a.balance * COALESCE((SELECT rate FROM kazfinance.exchange_rates er WHERE er.from_currency = a.currency AND er.to_currency = 'KZT' AND (er.valid_to IS NULL OR er.valid_to > now()) ORDER BY er.valid_from DESC LIMIT 1), 1), 2) AS balance_kzt
FROM kazfinance.customers c
JOIN kazfinance.accounts a ON a.customer_id = c.customer_id;

CREATE OR REPLACE VIEW kazfinance.customer_balance_summary_totals AS
SELECT
    customer_id,
    full_name,
    iin,
    email,
    daily_limit_kzt,
    SUM(balance_kzt) AS total_balance_kzt,
    SUM(balance_kzt)/daily_limit_kzt * 100 AS daily_limit_utilization_pct,
    RANK() OVER (ORDER BY SUM(balance_kzt) DESC) AS balance_rank
FROM kazfinance.customer_balance_summary
GROUP BY customer_id, full_name, iin, email, daily_limit_kzt;

CREATE OR REPLACE VIEW kazfinance.daily_transaction_report AS
SELECT
    t_date,
    type,
    SUM(total_volume) AS total_volume,
    SUM(count_tx) AS total_count,
    ROUND(AVG(avg_amount)::numeric,2) AS avg_amount,
    SUM(SUM(total_volume)) OVER (ORDER BY t_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total_volume,
    LAG(SUM(total_volume)) OVER (ORDER BY t_date) AS prev_day_volume,
    CASE WHEN LAG(SUM(total_volume)) OVER (ORDER BY t_date) IS NULL THEN NULL
         WHEN LAG(SUM(total_volume)) OVER (ORDER BY t_date) = 0 THEN NULL
         ELSE ROUND((SUM(total_volume) - LAG(SUM(total_volume)) OVER (ORDER BY t_date)) / LAG(SUM(total_volume)) OVER (ORDER BY t_date) * 100, 2)
    END AS day_over_day_growth_pct
FROM (
    SELECT
        created_at::date AS t_date,
        type,
        SUM(amount_kzt) AS total_volume,
        COUNT(*) AS count_tx,
        AVG(amount_kzt) AS avg_amount
    FROM kazfinance.transactions
    WHERE status = 'completed'
    GROUP BY created_at::date, type
) s
GROUP BY t_date, type
ORDER BY t_date;

CREATE OR REPLACE VIEW kazfinance.suspicious_activity_view
WITH (security_barrier = true) AS
SELECT transaction_id::text AS event_id, 'LARGE_TX' AS reason, t.*
FROM kazfinance.transactions t
WHERE COALESCE(t.amount_kzt,0) > 5000000
UNION
SELECT concat('CUST_HOUR_', to_char(created_at,'YYYYMMDDHH24'), '_', t.from_account_id)::text AS event_id, 'HIGH_FREQ_HOUR' AS reason, t.*
FROM kazfinance.transactions t
WHERE t.from_account_id IS NOT NULL
  AND EXISTS (
    SELECT 1 FROM (
      SELECT from_account_id, date_trunc('hour', created_at) AS hr, COUNT(*) AS cnt
      FROM kazfinance.transactions
      WHERE from_account_id = t.from_account_id
      GROUP BY from_account_id, date_trunc('hour', created_at)
      HAVING COUNT(*) > 10
    ) q WHERE q.from_account_id = t.from_account_id
  )
UNION
SELECT concat('RAPID_', t.from_account_id, '_', t.created_at)::text AS event_id, 'RAPID_SEQUENTIAL' AS reason, t.*
FROM kazfinance.transactions t
WHERE t.from_account_id IS NOT NULL
  AND EXISTS (
    SELECT 1 FROM kazfinance.transactions t2
    WHERE t2.from_account_id = t.from_account_id
      AND t2.transaction_id <> t.transaction_id
      AND abs(EXTRACT(EPOCH FROM (t2.created_at - t.created_at))) < 60
  );

CREATE OR REPLACE FUNCTION kazfinance.process_salary_batch(
    p_company_account_number TEXT,
    p_payments JSONB
) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE
    v_company_account RECORD;
    v_total NUMERIC := 0;
    v_idx INT := 0;
    v_elem JSONB;
    v_iin TEXT;
    v_amount NUMERIC;
    v_description TEXT;
    v_target_customer RECORD;
    v_target_account RECORD;
    v_success_count INT := 0;
    v_failed_count INT := 0;
    v_failed_details JSONB := '[]'::JSONB;
    v_lock_key BIGINT;
    v_batch_id UUID := gen_random_uuid();
    v_tx_id BIGINT;
BEGIN
    SELECT * INTO v_company_account FROM kazfinance.accounts WHERE account_number = p_company_account_number FOR UPDATE;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'code', 'COMPANY_ACCOUNT_NOT_FOUND', 'message', 'Company account not found');
    END IF;
    v_lock_key := v_company_account.account_id;
    PERFORM pg_advisory_lock(v_lock_key);
    BEGIN
        IF jsonb_typeof(p_payments) <> 'array' THEN
            RAISE EXCEPTION 'Payments must be a JSONB array';
        END IF;
        SELECT SUM((elem->>'amount')::numeric) INTO v_total
        FROM jsonb_array_elements(p_payments) elem;
        IF v_total IS NULL THEN v_total := 0; END IF;
        DECLARE
            total_in_company_currency NUMERIC;
            rate_kzt_to_company NUMERIC;
        BEGIN
            IF v_company_account.currency = 'KZT' THEN
                total_in_company_currency := v_total;
            ELSE
                SELECT rate INTO rate_kzt_to_company FROM kazfinance.exchange_rates
                  WHERE from_currency = 'KZT' AND to_currency = v_company_account.currency AND (valid_to IS NULL OR valid_to > now())
                  ORDER BY valid_from DESC LIMIT 1;
                IF rate_kzt_to_company IS NULL THEN
                    RAISE EXCEPTION 'No KZT->% rate found', v_company_account.currency;
                END IF;
                total_in_company_currency := ROUND(v_total * rate_kzt_to_company, 2);
            END IF;
        END;
        IF total_in_company_currency > v_company_account.balance THEN
            PERFORM pg_advisory_unlock(v_lock_key);
            RETURN jsonb_build_object('success', false, 'code', 'INSUFFICIENT_FUNDS_COMPANY', 'message', 'Company account has insufficient funds');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'pg_temp' AND tablename = 'batch_changes') THEN
            CREATE TEMP TABLE batch_changes (acc_id BIGINT PRIMARY KEY, delta NUMERIC);
        END IF;
        FOR v_idx IN 0 .. jsonb_array_length(p_payments)-1 LOOP
            v_elem := p_payments->v_idx;
            v_iin := v_elem->>'iin';
            v_amount := (v_elem->>'amount')::numeric;
            v_description := COALESCE(v_elem->>'description','salary');
            SAVEPOINT sp_pay;
            BEGIN
                SELECT * INTO v_target_customer FROM kazfinance.customers WHERE iin = v_iin;
                IF NOT FOUND THEN
                    v_failed_count := v_failed_count + 1;
                    v_failed_details := v_failed_details || jsonb_build_object('iin', v_iin, 'reason', 'CUSTOMER_NOT_FOUND', 'amount', v_amount);
                    ROLLBACK TO SAVEPOINT sp_pay;
                    CONTINUE;
                END IF;
                SELECT * INTO v_target_account FROM kazfinance.accounts WHERE customer_id = v_target_customer.customer_id AND is_active = TRUE AND currency = 'KZT' LIMIT 1;
                IF NOT FOUND THEN
                    SELECT * INTO v_target_account FROM kazfinance.accounts WHERE customer_id = v_target_customer.customer_id AND is_active = TRUE LIMIT 1;
                END IF;
                IF NOT FOUND THEN
                    v_failed_count := v_failed_count + 1;
                    v_failed_details := v_failed_details || jsonb_build_object('iin', v_iin, 'reason', 'ACCOUNT_NOT_FOUND', 'amount', v_amount);
                    ROLLBACK TO SAVEPOINT sp_pay;
                    CONTINUE;
                END IF;
                DECLARE
                    rate_kzt_to_target NUMERIC;
                    amt_in_target NUMERIC;
                    rate_kzt_to_company NUMERIC;
                    amt_in_company NUMERIC;
                BEGIN
                    IF v_target_account.currency = 'KZT' THEN
                        amt_in_target := v_amount;
                    ELSE
                        SELECT rate INTO rate_kzt_to_target FROM kazfinance.exchange_rates WHERE from_currency = 'KZT' AND to_currency = v_target_account.currency AND (valid_to IS NULL OR valid_to > now()) ORDER BY valid_from DESC LIMIT 1;
                        IF rate_kzt_to_target IS NULL THEN
                            ROLLBACK TO SAVEPOINT sp_pay;
                            v_failed_count := v_failed_count + 1;
                            v_failed_details := v_failed_details || jsonb_build_object('iin', v_iin, 'reason', 'RATE_TO_TARGET_MISSING', 'amount', v_amount);
                            CONTINUE;
                        END IF;
                        amt_in_target := ROUND(v_amount * rate_kzt_to_target, 2);
                    END IF;
                    IF v_company_account.currency = 'KZT' THEN
                        amt_in_company := v_amount;
                    ELSE
                        SELECT rate INTO rate_kzt_to_company FROM kazfinance.exchange_rates WHERE from_currency = 'KZT' AND to_currency = v_company_account.currency AND (valid_to IS NULL OR valid_to > now()) ORDER BY valid_from DESC LIMIT 1;
                        IF rate_kzt_to_company IS NULL THEN
                            ROLLBACK TO SAVEPOINT sp_pay;
                            v_failed_count := v_failed_count + 1;
                            v_failed_details := v_failed_details || jsonb_build_object('iin', v_iin, 'reason', 'RATE_TO_COMPANY_MISSING', 'amount', v_amount);
                            CONTINUE;
                        END IF;
                        amt_in_company := ROUND(v_amount * rate_kzt_to_company, 2);
                    END IF;
                    INSERT INTO batch_changes (acc_id, delta) VALUES (v_company_account.account_id, -amt_in_company)
                    ON CONFLICT (acc_id) DO UPDATE SET delta = batch_changes.delta + EXCLUDED.delta;
                    INSERT INTO batch_changes (acc_id, delta) VALUES (v_target_account.account_id, amt_in_target)
                    ON CONFLICT (acc_id) DO UPDATE SET delta = batch_changes.delta + EXCLUDED.delta;
                    INSERT INTO kazfinance.transactions (from_account_id, to_account_id, amount, currency, exchange_rate, amount_kzt, type, status, created_at, completed_at, description)
                    VALUES (v_company_account.account_id, v_target_account.account_id, v_amount, 'KZT', 1, v_amount, 'salary', 'pending', now(), NULL, v_description)
                    RETURNING transaction_id INTO v_tx_id;
                    v_success_count := v_success_count + 1;
                END;
            EXCEPTION WHEN OTHERS THEN
                ROLLBACK TO SAVEPOINT sp_pay;
                v_failed_count := v_failed_count + 1;
                v_failed_details := v_failed_details || jsonb_build_object('iin', v_iin, 'reason', SQLERRM, 'amount', v_amount);
                CONTINUE;
            END;
        END LOOP;
        FOR rec IN SELECT acc_id, delta FROM batch_changes LOOP
            UPDATE kazfinance.accounts SET balance = balance + rec.delta WHERE account_id = rec.acc_id;
        END LOOP;
        UPDATE kazfinance.transactions
        SET status = 'completed', completed_at = now()
        WHERE type = 'salary' AND from_account_id = v_company_account.account_id AND status = 'pending' AND created_at >= now() - INTERVAL '1 hour';
        REFRESH MATERIALIZED VIEW CONCURRENTLY IF EXISTS kazfinance.salary_batch_summary;
        PERFORM pg_advisory_unlock(v_lock_key);
        RETURN jsonb_build_object(
            'success', true,
            'batch_id', v_batch_id::text,
            'successful_count', v_success_count,
            'failed_count', v_failed_count,
            'failed_details', v_failed_details
        );
    EXCEPTION WHEN OTHERS THEN
        PERFORM pg_advisory_unlock(v_lock_key);
        RETURN jsonb_build_object('success', false, 'code', 'EXCEPTION', 'message', SQLERRM);
    END;
END;
$$;

CREATE MATERIALIZED VIEW IF NOT EXISTS kazfinance.salary_batch_summary AS
SELECT date_trunc('day', created_at) AS day, count(*) AS total_payments, SUM(amount_kzt) AS total_amount_kzt
FROM kazfinance.transactions
WHERE type = 'salary'
GROUP BY date_trunc('day', created_at)
ORDER BY day DESC;

CREATE UNIQUE INDEX IF NOT EXISTS idx_salary_batch_summary_day ON kazfinance.salary_batch_summary (day);
