-- The transform params must be usable after their initialization has been
-- rolled back. Each case needs a new session.
\set VERBOSITY terse

-- first call fails
\connect -
SELECT dbms_metadata.get_ddl('TABLE','no_such_table','gdmmm');
SELECT dbms_metadata.get_ddl('SEQUENCE','attach Line','gdmmm');
SELECT dbms_metadata.get_ddl('TABLE','table_all_child','gdmmm');

-- first call fails, same function called again
\connect -
SELECT dbms_metadata.get_ddl('TABLE','no_such_table','gdmmm');
SELECT dbms_metadata.get_ddl('TABLE','table_all_child','gdmmm');

-- first call is rolled back
\connect -
BEGIN;
SELECT dbms_metadata.get_ddl('TABLE','table_all_child','gdmmm');
ROLLBACK;
SELECT dbms_metadata.get_ddl('TABLE','table_all_child','gdmmm');

-- params are reset
RESET ALL;
SELECT dbms_metadata.get_ddl('TABLE','table_all_child','gdmmm');

-- the defaults can be restored more than once
CALL dbms_metadata.set_transform_param('SQLTERMINATOR',true);
CALL dbms_metadata.set_transform_param('DEFAULT');
SELECT current_setting('DBMS_METADATA.SQLTERMINATOR');
CALL dbms_metadata.set_transform_param('SQLTERMINATOR',true);
CALL dbms_metadata.set_transform_param('DEFAULT');
SELECT current_setting('DBMS_METADATA.SQLTERMINATOR');
