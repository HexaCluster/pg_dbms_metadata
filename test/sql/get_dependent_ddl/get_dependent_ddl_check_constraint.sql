-- Tables without a primary key or unique constraint. The table DDL is executed
-- in another schema to check that the constraints are kept with their names.
CREATE SCHEMA gdcon;
CREATE SCHEMA gdcopy;
CREATE TABLE gdcon.parent (id integer PRIMARY KEY);
CREATE TABLE gdcon.check_only (a integer, b integer, CONSTRAINT "Positive a" CHECK (a > 0), CONSTRAINT a_below_b CHECK (a < b));
CREATE TABLE gdcon.fkey_only (id integer CONSTRAINT fkey_only_fk REFERENCES gdcon.parent (id));
CREATE TABLE gdcon.check_and_fkey (id integer CONSTRAINT both_fk REFERENCES gdcon.parent (id) CONSTRAINT both_check CHECK (id > 0));
CREATE TABLE gdcon.no_constraint (a integer);

SELECT dbms_metadata.get_dependent_ddl('CONSTRAINT','check_only','gdcon');

SELECT dbms_metadata.get_ddl('TABLE','check_only','gdcon');

SELECT dbms_metadata.get_ddl('TABLE','fkey_only','gdcon');

SELECT dbms_metadata.get_ddl('TABLE','no_constraint','gdcon');

\set VERBOSITY terse
SELECT dbms_metadata.get_dependent_ddl('CONSTRAINT','fkey_only','gdcon');
\set VERBOSITY default

CALL dbms_metadata.set_transform_param('SQLTERMINATOR', true);
SELECT replace(dbms_metadata.get_ddl('TABLE', relname, 'gdcon'), 'gdcon.', 'gdcopy.')
  FROM pg_class
 WHERE relnamespace = 'gdcon'::regnamespace AND relkind = 'r'
 ORDER BY relname <> 'parent', relname
\gexec
CALL dbms_metadata.set_transform_param('SQLTERMINATOR', false);

-- constraints that are different in the copy
SELECT conrelid::regclass::text, conname, pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace = 'gdcon'::regnamespace AND contype <> 'n'
EXCEPT
SELECT replace(conrelid::regclass::text, 'gdcopy.', 'gdcon.'), conname, replace(pg_get_constraintdef(oid), 'gdcopy.', 'gdcon.') FROM pg_constraint WHERE connamespace = 'gdcopy'::regnamespace;

SET client_min_messages TO warning;
DROP SCHEMA gdcon CASCADE;
DROP SCHEMA gdcopy CASCADE;
RESET client_min_messages;
