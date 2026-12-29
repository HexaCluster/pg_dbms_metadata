SELECT dbms_metadata.get_ddl('INDEX','perf_index','gdmmm');

SELECT dbms_metadata.get_ddl('INDEX','Gin_Index_Name','gdmmm');

SELECT dbms_metadata.get_ddl('CONSTRAINT','child_uniq','gdmmm');

SELECT dbms_metadata.get_ddl('CONSTRAINT','Unique age','gdmmm');

SELECT dbms_metadata.get_ddl('CHECK_CONSTRAINT','check','gdmmm');

SELECT dbms_metadata.get_ddl('REF_CONSTRAINT','Fk_customer','gdmmm');

-- tests for schema as NULL
SET search_path TO public, gdmmm;

SELECT dbms_metadata.get_ddl('INDEX','perf_index');

SELECT dbms_metadata.get_ddl('INDEX','Gin_Index_Name');

SELECT dbms_metadata.get_ddl('CONSTRAINT','child_uniq');

SELECT dbms_metadata.get_ddl('CONSTRAINT','Unique age');

-- tests for a schema name that needs quotes
CREATE SCHEMA "Quoted Schema";
CREATE TABLE "Quoted Schema".t (a integer);
CREATE INDEX "Idx 1" ON "Quoted Schema".t (a);

SELECT dbms_metadata.get_ddl('INDEX','Idx 1','Quoted Schema');

SET search_path TO "Quoted Schema";

SELECT dbms_metadata.get_ddl('INDEX','Idx 1');

SET search_path TO public, gdmmm;
SET client_min_messages TO warning;
DROP SCHEMA "Quoted Schema" CASCADE;
RESET client_min_messages;
