CREATE TABLE IF NOT EXISTS orders (
    id SERIAL PRIMARY KEY,
    customer_id INT NOT NULL,
    amount NUMERIC(10, 2) NOT NULL,
    payload TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

INSERT INTO orders (customer_id, amount, payload)
SELECT
    (g % 100) + 1,
    ROUND((RANDOM() * 500 + 10)::numeric, 2),
    REPEAT('baseline-order-data-', 10)
FROM generate_series(1, 500) AS g;

-- Simulate an abandoned logical replication slot left behind by an analytics backfill
SELECT pg_create_logical_replication_slot('analytics_sync_slot', 'pgoutput');
