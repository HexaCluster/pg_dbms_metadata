SELECT dbms_metadata.get_ddl('SEQUENCE','attach Line','gdmmm');

-- tests for schema as NULL
SET search_path TO public, gdmmm;

SELECT dbms_metadata.get_ddl('SEQUENCE','attach Line');

-- tests for a schema name that needs quotes
CREATE SCHEMA "Quoted Schema";
CREATE SEQUENCE "Quoted Schema"."Seq 1" START WITH 5;

SELECT dbms_metadata.get_ddl('SEQUENCE','Seq 1','Quoted Schema');

SET search_path TO "Quoted Schema";

SELECT dbms_metadata.get_ddl('SEQUENCE','Seq 1');

SET search_path TO public, gdmmm;
SET client_min_messages TO warning;
DROP SCHEMA "Quoted Schema" CASCADE;
RESET client_min_messages;
