-- The table DDL is executed in another schema to check that the partition key
-- is the same.
CREATE SCHEMA gdpart;
CREATE SCHEMA gdcopy;
CREATE TABLE gdpart.key_order (a integer, b integer, c integer) PARTITION BY RANGE (c, a, b);
CREATE TABLE gdpart.key_hash (a integer, "B" integer) PARTITION BY HASH ("B", a);
CREATE TABLE gdpart.key_expression (a integer, b integer) PARTITION BY RANGE ((a + b));
CREATE TABLE gdpart.key_mixed (a integer, b integer, c text) PARTITION BY RANGE (b, lower(c), a);
CREATE TABLE gdpart.key_options (a text, b text) PARTITION BY RANGE (b COLLATE "C", a text_pattern_ops);
CREATE TABLE gdpart.key_list (a integer, b text) PARTITION BY LIST (upper(b));
CREATE TABLE gdpart.not_partitioned (a integer);

SELECT dbms_metadata.get_ddl('TABLE', relname, 'gdpart')
  FROM pg_class
 WHERE relnamespace = 'gdpart'::regnamespace
 ORDER BY relname;

SELECT replace(dbms_metadata.get_ddl('TABLE', relname, 'gdpart'), 'gdpart.', 'gdcopy.')
  FROM pg_class
 WHERE relnamespace = 'gdpart'::regnamespace
 ORDER BY relname
\gexec

SELECT o.relname, pg_get_partkeydef(o.oid) AS partition_key, pg_get_partkeydef(o.oid) IS NOT DISTINCT FROM pg_get_partkeydef(c.oid) AS same_in_copy
  FROM pg_class o LEFT JOIN pg_class c ON c.relname = o.relname AND c.relnamespace = 'gdcopy'::regnamespace
 WHERE o.relnamespace = 'gdpart'::regnamespace
 ORDER BY o.relname;

-- without the partition key
CALL dbms_metadata.set_transform_param('PARTITIONING', false);
SELECT dbms_metadata.get_ddl('TABLE', 'key_order', 'gdpart');
CALL dbms_metadata.set_transform_param('PARTITIONING', true);

SET client_min_messages TO warning;
DROP SCHEMA gdpart CASCADE;
DROP SCHEMA gdcopy CASCADE;
RESET client_min_messages;
