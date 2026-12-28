-- test for retrieving dependent index constraint ddl
\i test/sql/get_dependent_ddl/get_dependent_ddl_index_constraint.sql

-- test for retrieving dependent sequence ddl
\i test/sql/get_dependent_ddl/get_dependent_ddl_sequence.sql

-- test for retrieving dependent trigger ddl
\i test/sql/get_dependent_ddl/get_dependent_ddl_trigger.sql

-- test for retrieving dependent enum ddl
\i test/sql/get_dependent_ddl/get_dependent_ddl_enum.sql


-- Test check constraints of tables without primary key
\i test/sql/get_dependent_ddl/get_dependent_ddl_check_constraint.sql
