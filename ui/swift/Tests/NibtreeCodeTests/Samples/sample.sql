-- Orders of a year
CREATE TABLE orders (
  id INTEGER PRIMARY KEY,
  name VARCHAR(255) NOT NULL DEFAULT 'it''s',
  total DECIMAL(10, 2),
  "from" timestamp
);
/* A comment /* in a comment */ goes on */
SELECT o.id, count(*) AS n, o.total * 1.5e-3 + .5, o.name || ' (' || c.city || ')'
FROM orders o
LEFT JOIN customers AS c ON c.id = o.customer_id AND c.active = TRUE
WHERE o.total >= 100 AND o.name LIKE '%a\' OR c.city IS NULL
  AND o.key IN (?, ?name, ?'a b', :other, @var, $1)
  AND flags = 0x1F AND bits = b'0101' AND hex = X'2F' AND text = E'it\'s'
GROUP BY o.id HAVING count(*) > 1 ORDER BY n DESC LIMIT 10;
UPDATE orders SET total = total - 1, state = false WHERE id <> 7;
INSERT INTO "odd table" VALUES (1, 'a', NULL, unknown, current_date);
select größe, _private, x1y from public.orders where a.select = b.date;
BEGIN; COMMIT; end-exec
{ [ `tick` ] } \ é
SELECT 'never ends
FROM orders;
