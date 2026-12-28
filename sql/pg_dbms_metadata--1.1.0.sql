----
-- Script to create the objects of the pg_dbms_metadata extension
----

----
-- DBMS_METADATA.GET_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_ddl (object_type text, name text, schema text DEFAULT NULL)
    RETURNS text
    AS $$
DECLARE
    l_return text;
BEGIN
    CASE object_type
    WHEN 'TABLE' THEN
        l_return := dbms_metadata.get_table_ddl (schema, name);
    WHEN 'VIEW' THEN
        l_return := dbms_metadata.get_view_ddl (schema, name);
    WHEN 'SEQUENCE' THEN
        l_return := dbms_metadata.get_sequence_ddl (schema, name);
    WHEN 'PROCEDURE' THEN
        l_return := dbms_metadata.get_routine_ddl (schema, name, object_type);
    WHEN 'FUNCTION' THEN
        l_return := dbms_metadata.get_routine_ddl (schema, name, object_type);
    WHEN 'TRIGGER' THEN
        l_return := dbms_metadata.get_trigger_ddl (schema, name);
    WHEN 'INDEX' THEN
        l_return := dbms_metadata.get_index_ddl (schema, name);
    WHEN 'CONSTRAINT' THEN
        l_return := dbms_metadata.get_constraint_ddl (schema, name);
    WHEN 'CHECK_CONSTRAINT' THEN
        l_return := dbms_metadata.get_check_constraint_ddl (schema, name);
    WHEN 'REF_CONSTRAINT' THEN
        l_return := dbms_metadata.get_ref_constraint_ddl (schema, name);
    WHEN 'TYPE' THEN
        l_return := dbms_metadata.get_type_ddl (schema, name);
    WHEN 'ENUM' THEN
        l_return := dbms_metadata.get_enum_ddl(schema, name);
    ELSE
        -- Need to add other object types
        RAISE EXCEPTION 'Unknown type';
    END CASE;
    RETURN l_return;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_ddl (text, text, text) IS 'Retrieves DDL of database objects. Supported object types are TABLE, VIEW, SEQUENCE, PROCEDURE, FUNCTION.';

REVOKE ALL ON FUNCTION dbms_metadata.get_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_DEPENDENT_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_dependent_ddl (object_type text, base_object_name text, base_object_schema text DEFAULT NULL)
    RETURNS text
    AS $$
DECLARE
    l_return text;
BEGIN
    CASE object_type
    WHEN 'SEQUENCE' THEN
        -- This is not there in oracle
        l_return := dbms_metadata.get_sequence_ddl_of_table (base_object_schema, base_object_name);
    WHEN 'TRIGGER' THEN
        l_return := dbms_metadata.get_triggers_ddl_of_table (base_object_schema, base_object_name);
    WHEN 'CONSTRAINT' THEN
        l_return := dbms_metadata.get_constraints_ddl_of_table (base_object_schema, base_object_name);
    WHEN 'REF_CONSTRAINT' THEN
        l_return := dbms_metadata.get_ref_constraints_ddl_of_table (base_object_schema, base_object_name);
    WHEN 'INDEX' THEN
        l_return := dbms_metadata.get_indexes_ddl_of_table (base_object_schema, base_object_name);
    WHEN 'ENUM' THEN
        l_return := dbms_metadata.get_enums_ddl_of_table(base_object_schema, base_object_name);
    ELSE
        -- Need to add other object types
        RAISE EXCEPTION 'Unknown type';
    END CASE;
    RETURN l_return;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_dependent_ddl (text, text, text) IS 'Retrieves DDL of dependent objects on provided base object. Supported dependent object types are SEQUENCE, CONSTRAINT, INDEX.';

REVOKE ALL ON FUNCTION dbms_metadata.get_dependent_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_GRANTED_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_granted_ddl (object_type text, grantee text)
    RETURNS text
    AS $$
DECLARE
    l_return text;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    CASE object_type
    WHEN 'ROLE_GRANT' THEN
        l_return := dbms_metadata.get_granted_roles_ddl (grantee);
    ELSE
        -- Need to add other object types
        RAISE EXCEPTION 'Unknown type';
    END CASE;
    RETURN l_return;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_granted_ddl (text, text) IS 'Retrieves the SQL statements to recreate granted privileges and roles for a specified grantee.';

REVOKE ALL ON FUNCTION dbms_metadata.get_granted_ddl FROM PUBLIC;


----
-- DBMS_METADATA.SET_TRANSFORM_PARAM
----
CREATE OR REPLACE PROCEDURE dbms_metadata.set_transform_param(name text, value text)
    AS $$
DECLARE
    l_allowed_names text[] := ARRAY[];
BEGIN
    IF NOT name = ANY(l_allowed_names) THEN
        RAISE EXCEPTION 'Name:% is not supported for value as text', name;
        RETURN;
    END IF;
    PERFORM set_config('DBMS_METADATA.' || name, value, false);
END;
$$
LANGUAGE plpgsql;

COMMENT ON PROCEDURE dbms_metadata.set_transform_param (text, text) IS 'Used to customize DDL through configuring session-level transform params.';

REVOKE ALL ON PROCEDURE dbms_metadata.set_transform_param FROM PUBLIC;

CREATE OR REPLACE PROCEDURE dbms_metadata.set_transform_param(name text, value boolean DEFAULT true)
    AS $$
DECLARE
    l_allowed_names text[] := ARRAY['DEFAULT', 'SQLTERMINATOR', 'CONSTRAINTS', 'REF_CONSTRAINTS', 'PARTITIONING', 'SEGMENT_ATTRIBUTES', 'STORAGE'];
BEGIN
    IF NOT name = ANY(l_allowed_names) THEN
        RAISE EXCEPTION 'Name:% is not supported for value as boolean', name;
        RETURN;
    ELSIF name = 'DEFAULT' THEN
        IF value THEN
            PERFORM dbms_metadata.set_default_transform_params();
        END IF;
    ELSE
        PERFORM set_config('DBMS_METADATA.' || name, value::text, false);
    END IF;
END;
$$
LANGUAGE plpgsql;

----
-- DBMS_METADATA.INIT_TRANSFORM_PARAMS
----
CREATE FUNCTION dbms_metadata.init_transform_params()
RETURNS void AS $$
DECLARE
    l_sqlterminator_guc text;
    l_constraints_guc text;
    l_ref_constraints_guc text;
    l_partitioning_guc text;
    l_segment_attributes_guc text;
    l_storage_guc text;
BEGIN
    -- Initialize all transform params to their default values if they have not been set before
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR', true) INTO l_sqlterminator_guc;
    IF l_sqlterminator_guc IS NULL THEN
        PERFORM set_config('DBMS_METADATA.SQLTERMINATOR', 'false', false);
    END IF;
    SELECT current_setting('DBMS_METADATA.CONSTRAINTS', true) INTO l_constraints_guc;
    IF l_constraints_guc IS NULL THEN
        PERFORM set_config('DBMS_METADATA.CONSTRAINTS', 'true', false);
    END IF;
    SELECT current_setting('DBMS_METADATA.REF_CONSTRAINTS', true) INTO l_ref_constraints_guc;
    IF l_ref_constraints_guc IS NULL THEN
        PERFORM set_config('DBMS_METADATA.REF_CONSTRAINTS', 'true', false);
    END IF;
    SELECT current_setting('DBMS_METADATA.PARTITIONING', true) INTO l_partitioning_guc;
    IF l_partitioning_guc IS NULL THEN
        PERFORM set_config('DBMS_METADATA.PARTITIONING', 'true', false);
    END IF;
    SELECT current_setting('DBMS_METADATA.SEGMENT_ATTRIBUTES', true) INTO l_segment_attributes_guc;
    IF l_segment_attributes_guc IS NULL THEN
        PERFORM set_config('DBMS_METADATA.SEGMENT_ATTRIBUTES', 'true', false);
    END IF;
    SELECT current_setting('DBMS_METADATA.STORAGE', true) INTO l_storage_guc;
    IF l_storage_guc IS NULL THEN
        PERFORM set_config('DBMS_METADATA.STORAGE', 'true', false);
    END IF;
END;
$$
LANGUAGE plpgsql IMMUTABLE;

----
-- DBMS_METADATA.SET_DEFAULT_TRANSFORM_PARAMS
----
CREATE FUNCTION dbms_metadata.set_default_transform_params()
RETURNS void AS $$
BEGIN
    -- If true, Append a SQL terminator
    PERFORM set_config('DBMS_METADATA.SQLTERMINATOR', 'false', false);
    -- If true, include all non-referential table constraints
    PERFORM set_config('DBMS_METADATA.CONSTRAINTS', 'true', false);
    -- If true, include all referential constraints
    PERFORM set_config('DBMS_METADATA.REF_CONSTRAINTS', 'true', false);
    -- If TRUE, include partitioning clauses in the DDL
    PERFORM set_config('DBMS_METADATA.PARTITIONING', 'true', false);
    -- If TRUE, include segment attributes clauses in the DDL
    PERFORM set_config('DBMS_METADATA.SEGMENT_ATTRIBUTES', 'true', false);
    -- If TRUE, include storage clauses in the DDL. Ignored if SEGMENT_ATTRIBUTES is FALSE
    PERFORM set_config('DBMS_METADATA.STORAGE', 'true', false);
END;
$$
LANGUAGE plpgsql IMMUTABLE;

COMMENT ON FUNCTION dbms_metadata.set_default_transform_params() IS 'Used to set default values to all transform params.';

REVOKE ALL ON FUNCTION dbms_metadata.set_default_transform_params FROM PUBLIC;

------------------------------------------------------------------------------
-- DBMS_METADATA.GET_DDL utility functions
------------------------------------------------------------------------------

----
-- DBMS_METADATA.GET_TABLE_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_table_ddl (schema_name text, table_name text)
    RETURNS text
    AS $$
DECLARE
    l_oid oid;
    l_schema_name text;
    l_table_name text;
    l_table_def text;
    l_tab_comments text;
    l_col_rec text;
    l_col_comments text;
    l_return text;
    l_partitioning_type text;
    l_partitioned_columns text;
    l_storage_options text;
    l_relpersistence text;
    l_constraints text;
    l_ref_constraints text;
    l_sqlterminator_guc boolean;
    l_constraints_guc boolean;
    l_ref_constraints_guc boolean;
    l_partitioning_guc boolean;
    l_segment_attributes_guc boolean;
    l_storage_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;
    SELECT current_setting('DBMS_METADATA.CONSTRAINTS')::boolean INTO l_constraints_guc;
    SELECT current_setting('DBMS_METADATA.REF_CONSTRAINTS')::boolean INTO l_ref_constraints_guc;
    SELECT current_setting('DBMS_METADATA.PARTITIONING')::boolean INTO l_partitioning_guc;
    SELECT current_setting('DBMS_METADATA.SEGMENT_ATTRIBUTES')::boolean INTO l_segment_attributes_guc;
    SELECT current_setting('DBMS_METADATA.STORAGE')::boolean INTO l_storage_guc;

    /*  Getting the OID of the table. We will make remaining code in this function independent of parameters passed.
        For ex: when schema passed is null
        This sql statement is also used in many routines below */
    SELECT dbms_metadata.get_object_oid('TABLE', schema_name, table_name) INTO l_oid;

    /*  We will get schema and object names so that we will not depend on parameters passed.
        For ex: when schema passed is null
        Also we are checking oid returned is of desired object type
        This sql statement is also used in many routines below */
    SELECT n.nspname, c.relname INTO STRICT l_schema_name, l_table_name
    FROM pg_class c
    JOIN pg_namespace n ON c.relnamespace = n.oid
    WHERE c.oid = l_oid
        AND c.relkind in ('r', 'p');

    -- Following SQL would get -
    -- 1. The list of columns of the Table in the order of the attnum
    -- 2. Datatypes set to the columns
    -- 3. DEFAULT values, generation expressions and identity options set to the columns
    -- 4. NOT NULL constraints set to the columns
    SELECT
        string_agg(a.col, ',')
    FROM (
        SELECT
            concat(quote_ident(a.attname) || ' ' || format_type(a.atttypid, a.atttypmod), ' ', (
                    SELECT
                        CASE a.attgenerated
                            WHEN 's' THEN concat('GENERATED ALWAYS AS (', pg_catalog.pg_get_expr(d.adbin, d.adrelid), ') STORED')
                            WHEN 'v' THEN concat('GENERATED ALWAYS AS (', pg_catalog.pg_get_expr(d.adbin, d.adrelid), ') VIRTUAL')
                            ELSE concat('DEFAULT ', pg_catalog.pg_get_expr(d.adbin, d.adrelid))
                        END
                    FROM pg_catalog.pg_attrdef d
                    WHERE
                        d.adrelid = a.attrelid
                        AND d.adnum = a.attnum
                        AND a.atthasdef), CASE a.attidentity
                        WHEN 'a' THEN 'GENERATED ALWAYS AS IDENTITY'
                        WHEN 'd' THEN 'GENERATED BY DEFAULT AS IDENTITY'
                    END, (
                    -- No row for a partition, the sequence belongs to the partitioned table
                    SELECT
                        concat(' (START WITH ', s.seqstart, ' INCREMENT BY ', s.seqincrement, ' MINVALUE ', s.seqmin, ' MAXVALUE ', s.seqmax, ' CACHE ', s.seqcache, CASE WHEN s.seqcycle THEN ' CYCLE' ELSE ' NO CYCLE' END, ')')
                    FROM pg_catalog.pg_sequence s
                    JOIN pg_catalog.pg_depend p ON p.classid = 'pg_catalog.pg_class'::regclass
                        AND p.objid = s.seqrelid
                    WHERE
                        p.refclassid = 'pg_catalog.pg_class'::regclass
                        AND p.refobjid = a.attrelid
                        AND p.refobjsubid = a.attnum
                        AND p.deptype = 'i'), CASE WHEN a.attnotnull THEN
                        ' NOT NULL'
                    END) AS "col"
        FROM
            pg_attribute a
            JOIN pg_class b ON a.attrelid = b.oid
        WHERE
            a.attname NOT IN ('tableoid', 'cmax', 'xmax', 'cmin', 'xmin', 'ctid')
            AND attisdropped IS FALSE
            AND b.oid = l_oid
        ORDER BY
            attnum) a INTO l_table_def;

    IF l_segment_attributes_guc THEN
        -- Get table persistence
        SELECT relpersistence INTO STRICT l_relpersistence
        FROM pg_class
        WHERE oid = l_oid
            AND relpersistence IN ('p','u');
    END IF;

    -- Add Table DDL with its columns and their datatypes to the Output
    l_return := concat(l_return, '-- Table definition' || chr(10) || 'CREATE '|| CASE l_relpersistence WHEN 'u' THEN 'UNLOGGED ' ELSE '' END ||'TABLE ' || quote_ident(l_schema_name) || '.' || quote_ident(l_table_name) || ' (' || l_table_def || ')');

    IF l_partitioning_guc THEN
        -- Get partitioning info of table
        SELECT
            CASE
                WHEN pt.partstrat = 'r' THEN 'RANGE'
                WHEN pt.partstrat = 'l' THEN 'LIST'
                WHEN pt.partstrat = 'h' THEN 'HASH'
                ELSE null
            END AS partitioning_type,
            string_agg(quote_ident(a.attname), ', ') AS partitioned_columns
        INTO l_partitioning_type, l_partitioned_columns
        FROM
            pg_class c
        LEFT JOIN pg_partitioned_table pt ON c.oid = pt.partrelid
        LEFT JOIN pg_attribute a ON c.oid = a.attrelid
        WHERE
            c.oid = l_oid
            AND a.attnum = ANY(pt.partattrs)
            AND a.attnum > 0
        GROUP BY c.relname, pt.partstrat;

        -- Add partitioning if any
        IF l_partitioning_type IS NOT NULL THEN
            l_return := concat(l_return, ' PARTITION BY ' || l_partitioning_type || '(' || l_partitioned_columns || ')');
        END IF;
    END IF;

    IF l_segment_attributes_guc AND l_storage_guc THEN
        -- Get storage parameters
        SELECT array_to_string(reloptions, ',') INTO l_storage_options
        FROM pg_class
        WHERE oid = l_oid;

        IF l_storage_options IS NOT NULL THEN
            l_return := concat(l_return, ' WITH (' || l_storage_options || ')');
        END IF;
    END IF;

    IF l_sqlterminator_guc THEN
        -- Add semi-colon at end
        l_return := concat(l_return, ';');
    END IF;

    -- Get comments on the Table if any
    SELECT
        'COMMENT ON TABLE ' || quote_ident(l_schema_name) || '.' || quote_ident(l_table_name) || ' IS '|| quote_literal(obj_description(l_oid)) || '' || CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END INTO l_tab_comments
    FROM pg_class
    WHERE relkind = 'r';
    -- Get comments on the columns of the Table if any
    FOR l_col_rec IN (
        SELECT
            'COMMENT ON COLUMN ' || quote_ident(l_schema_name) || '.' || quote_ident(l_table_name) || '.' || quote_ident(attname) || ' IS '|| quote_literal(pg_catalog.col_description(l_oid, attnum)) || '' || CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END
        FROM
            pg_catalog.pg_attribute
        WHERE
            attname NOT IN ('tableoid', 'cmax', 'xmax', 'cmin', 'xmin', 'ctid')
            AND attisdropped IS FALSE
            AND attrelid = l_oid
            AND pg_catalog.col_description(l_oid, attnum) IS NOT NULL)
        LOOP
            IF l_col_comments IS NULL THEN
                l_col_comments := concat(l_col_rec, chr(10));
            ELSE
                l_col_comments := concat(l_col_comments, l_col_rec, chr(10));
            END IF;
        END LOOP;

    -- Append Comments on Table to the Output
    l_return := concat(l_return, (chr(10) || chr(10) || '-- Table comments' || chr(10) || l_tab_comments));
    -- Append Comments on Columns of Table to the Output
    l_return := concat(l_return, (chr(10) || chr(10) || '-- Column comments' || chr(10) || l_col_comments));

    BEGIN
        IF l_constraints_guc THEN
            l_constraints := dbms_metadata.get_constraints_ddl_of_table(l_schema_name, l_table_name);
            l_return := concat(l_return, (chr(10) || chr(10) || '-- Constraints' || chr(10) || l_constraints));
        END IF;

        IF l_ref_constraints_guc THEN
            l_ref_constraints := dbms_metadata.get_ref_constraints_ddl_of_table(l_schema_name, l_table_name);
            l_return := concat(l_return, (chr(10) || chr(10) || '-- Referential constraints' || chr(10) || l_ref_constraints));
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            NULL;
    END;

    -- Return the final Table DDL prepared with Comments on Table and Columns
    RETURN l_return;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION 'Table with name % not found. Please provide schema name.', table_name;
        ELSE
            RAISE EXCEPTION 'Table with name % not found in schema %', table_name, schema_name;
        END IF;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_table_ddl (text, text) IS 'This function retrieves a basic table DDL without constraints and indexes. DDL will include list of columns of the table, along with datatypes, DEFAULT values and NOT NULL constraints, in the order of the attnum. DDL will also include comments on table and columns if any.';

REVOKE ALL ON FUNCTION dbms_metadata.get_table_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_VIEW_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_view_ddl (schema_name text, view_name text)
    RETURNS text
    AS $$
DECLARE
    l_oid oid;
    l_schema_name text;
    l_view_name text;
    l_return text;
    l_sqlterminator_guc boolean;
BEGIN

    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT dbms_metadata.get_object_oid('VIEW', schema_name, view_name) INTO l_oid;

    SELECT n.nspname, c.relname INTO STRICT l_schema_name, l_view_name
    FROM pg_class c
    JOIN pg_namespace n ON c.relnamespace = n.oid
    WHERE c.oid = l_oid
        AND c.relkind = 'v';

    SELECT 'CREATE VIEW ' || quote_ident(l_schema_name) || '.' || quote_ident(l_view_name) || ' AS ' || pg_get_viewdef(l_oid) INTO STRICT l_return;

    IF l_return IS NULL THEN
        RAISE EXCEPTION 'View % not found in schema %', view_name, schema_name;
    END IF;

    IF NOT l_sqlterminator_guc THEN
        l_return := TRIM(TRAILING ';' FROM l_return);
    END IF;
    RETURN l_return;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION 'View with name % not found. Please provide schema name.', view_name;
        ELSE
            RAISE EXCEPTION 'View with name % not found in schema %', view_name, schema_name;
        END IF;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_view_ddl (text, text) IS 'This function retrieves DDL of a view';

REVOKE ALL ON FUNCTION dbms_metadata.get_view_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_SEQUENCE_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_sequence_ddl (schema_name text, sequence_name text)
    RETURNS text
    AS $$
DECLARE
    l_oid oid;
    l_return text;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT dbms_metadata.get_object_oid('SEQUENCE', schema_name, sequence_name) INTO STRICT l_oid;

    SELECT
        'CREATE SEQUENCE ' || quote_ident(s.schemaname) || '.' || quote_ident(s.sequencename) || ' START WITH ' || start_value || ' INCREMENT BY ' || increment_by || ' MINVALUE ' || min_value || ' MAXVALUE ' || max_value || ' CACHE ' || cache_size || ' ' || CASE WHEN CYCLE IS TRUE THEN
            'CYCLE'
        ELSE
            'NO CYCLE'
        END || CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END INTO STRICT l_return
    FROM
        pg_sequences s
    JOIN
        pg_class c ON s.schemaname::regnamespace = c.relnamespace AND s.sequencename = c.relname
    WHERE
        c.oid = l_oid
        AND c.relkind = 'S';
    RETURN l_return;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION 'Sequence with name % not found. Please provide schema name.', sequence_name;
        ELSE
            RAISE EXCEPTION 'Sequence with name % not found in schema %', sequence_name, schema_name;
        END IF;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_sequence_ddl (text, text) IS 'This function retrieves DDL of a sequence';

REVOKE ALL ON FUNCTION dbms_metadata.get_sequence_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_ROUTINE_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_routine_ddl (schema_name text, routine_name text, routine_type text DEFAULT 'procedure')
    RETURNS text
    AS $$
DECLARE
    l_schema_oid oid;
    l_signature oid;
    l_paren integer;
    routine_def text;
    routine_code text;
    routine_type_flag "char";
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    CASE WHEN routine_type = 'PROCEDURE' THEN
        routine_type_flag = 'p';
    WHEN routine_type = 'FUNCTION' THEN
        routine_type_flag = 'f';
    END CASE;

    IF schema_name IS NOT NULL THEN
        SELECT dbms_metadata.get_schema_oid(schema_name) INTO l_schema_oid;
    END IF;

    -- A routine name followed by its argument list, for example
    -- 'my_function(char, char)', selects one overloaded routine only.
    -- This is only tried when no routine has exactly that name, because
    -- before PostgreSQL 16 to_regprocedure() raises an error on bad syntax.
    l_paren := strpos(routine_name, '(');
    IF l_paren > 1 AND right(routine_name, 1) = ')'
       AND NOT EXISTS (
           SELECT 1 FROM pg_proc p
           WHERE p.proname = routine_name
             AND p.prokind = routine_type_flag
             AND (l_schema_oid IS NULL OR p.pronamespace = l_schema_oid)
       )
    THEN
        SELECT to_regprocedure(
                   CASE WHEN schema_name IS NULL THEN '' ELSE quote_ident(schema_name) || '.' END
                   || quote_ident(btrim(left(routine_name, l_paren - 1)))
                   || substr(routine_name, l_paren)
               )::oid INTO l_signature;
    END IF;

    -- Without argument list, all overloaded routines with that name are
    -- returned, ordered by their argument list so that the output is stable.
    FOR routine_def IN
        SELECT
            pg_get_functiondef(p.oid)
        FROM
            pg_proc p
        WHERE
            p.prokind = routine_type_flag
            AND (
                p.oid = l_signature
                OR (
                    p.proname = routine_name
                    AND CASE WHEN l_schema_oid IS NULL THEN pg_function_is_visible(p.oid)
                             ELSE p.pronamespace = l_schema_oid
                        END
                )
            )
        ORDER BY
            pg_get_function_identity_arguments(p.oid)
    LOOP
        IF l_sqlterminator_guc THEN
            routine_def := concat(routine_def, ';');
        END IF;
        IF routine_code IS NULL THEN
            routine_code := routine_def;
        ELSE
            routine_code := concat(routine_code, E'\n', routine_def);
        END IF;
    END LOOP;

    IF routine_code IS NULL THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION '% with name % not found. Please provide schema name.', routine_type, routine_name;
        ELSE
            RAISE EXCEPTION '% with name % not found in schema %', routine_type, routine_name, schema_name;
        END IF;
    END IF;

    RETURN routine_code;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_routine_ddl (text, text, text) IS 'This function retrieves DDL of a procedure/function';

REVOKE ALL ON FUNCTION dbms_metadata.get_routine_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_INDEX_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_index_ddl(schema_name text, index_name text)
RETURNS text AS
$$
DECLARE
    l_oid oid;
    index_def text;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT dbms_metadata.get_object_oid('INDEX', schema_name, index_name) INTO STRICT l_oid;

    SELECT i.indexdef INTO STRICT index_def
    FROM pg_indexes i
    JOIN pg_class c
        ON i.schemaname::regnamespace = c.relnamespace AND i.indexname = c.relname
    WHERE
        c.oid = l_oid
        AND c.relkind = 'i';

    IF l_sqlterminator_guc THEN
        index_def := concat(index_def, ';');
    END IF;
    RETURN index_def;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION 'Index with name % not found. Please provide schema name.',index_name;
        ELSE
            RAISE EXCEPTION 'Index with name % not found in schema %',index_name, schema_name;
        END IF;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_index_ddl (text, text) IS 'This function retrieves DDL of an index';

REVOKE ALL ON FUNCTION dbms_metadata.get_index_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_CONSTRAINT_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_constraint_ddl(schema_name text, constraint_name text)
RETURNS text AS
$$
DECLARE
    l_oid oid;
    alter_statement text;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT dbms_metadata.get_object_oid('CONSTRAINT', schema_name, constraint_name) INTO l_oid;

    SELECT format('ALTER TABLE %I.%I ADD CONSTRAINT %I %s', n.nspname, cl.relname, conname, pg_catalog.pg_get_constraintdef(con.oid, TRUE))
    INTO STRICT alter_statement
    FROM pg_constraint con
    JOIN pg_class cl ON con.conrelid = cl.oid
    JOIN pg_class cc ON con.connamespace = cc.relnamespace AND con.conname = cc.relname
    JOIN pg_namespace n ON cc.relnamespace = n.oid
    WHERE cc.oid = l_oid
        AND cc.relkind = 'i'
        AND contype <> 'f';

    IF l_sqlterminator_guc THEN
        alter_statement := concat(alter_statement, ';');
    END IF;
    RETURN alter_statement;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION 'Constraint with name % not found. Please provide schema name.',constraint_name;
        ELSE
            RAISE EXCEPTION 'Constraint with name % not found in schema %',constraint_name, schema_name;
        END IF;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_constraint_ddl (text, text) IS 'This function retrieves DDL of a constraint';

REVOKE ALL ON FUNCTION dbms_metadata.get_constraint_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_CHECK_CONSTRAINT_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_check_constraint_ddl(schema_name text, constraint_name text)
RETURNS text AS
$$
DECLARE
    alter_statement text;
    l_sqlterminator_guc boolean;
BEGIN
    IF schema_name IS NULL THEN
        RAISE EXCEPTION 'schema cannot be null for type CHECK_CONSTRAINT';
    END IF;

    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT format('ALTER TABLE %I.%I ADD CONSTRAINT %I %s', schema_name, cl.relname, conname, pg_catalog.pg_get_constraintdef(con.oid, TRUE))
    INTO STRICT alter_statement
    FROM pg_constraint con
    JOIN pg_class cl ON con.conrelid = cl.oid
    WHERE conname = constraint_name
        AND contype = 'c'
        AND connamespace = (SELECT oid FROM pg_namespace WHERE nspname = schema_name);

    IF l_sqlterminator_guc THEN
        alter_statement := concat(alter_statement, ';');
    END IF;

    RETURN alter_statement;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE EXCEPTION 'Check constraint with name % not found in schema %',constraint_name, schema_name;
    WHEN TOO_MANY_ROWS THEN
        /* In postgres there can be duplicate check constraint names defined in one schema, as long as they belong to different tables
           So we need error out if the check constraint name is duplicated */
        RAISE EXCEPTION 'Duplicate check constraints found with name % in schema %', constraint_name, schema_name;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_check_constraint_ddl (text, text) IS 'This function retrieves DDL of a check constraint';

REVOKE ALL ON FUNCTION dbms_metadata.get_check_constraint_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_REF_CONSTRAINT_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_ref_constraint_ddl(schema_name text, constraint_name text)
RETURNS text AS
$$
DECLARE
    alter_statement text;
    l_sqlterminator_guc boolean;
BEGIN
    IF schema_name IS NULL THEN
        RAISE EXCEPTION 'schema cannot be null for type REF_CONSTRAINT';
    END IF;

    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT format('ALTER TABLE %I.%I ADD CONSTRAINT %I %s', schema_name, cl.relname, conname, pg_catalog.pg_get_constraintdef(con.oid, TRUE))
    INTO STRICT alter_statement
    FROM pg_constraint con
    JOIN pg_class cl ON con.conrelid = cl.oid
    WHERE conname = constraint_name
        AND contype = 'f'
        AND connamespace = (SELECT oid FROM pg_namespace WHERE nspname = schema_name);

    IF l_sqlterminator_guc THEN
        alter_statement := concat(alter_statement, ';');
    END IF;
    RETURN alter_statement;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE EXCEPTION 'Referential constraint with name % not found in schema %',constraint_name, schema_name;
    WHEN TOO_MANY_ROWS THEN
        /* In postgres there can be duplicate ref constraint names defined in one schema, as long as they belong to different tables
           So we need to check and error out if the ref constraint name is duplicated */
        RAISE EXCEPTION 'Duplicate ref constraints found with name % in schema %', constraint_name, schema_name;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_ref_constraint_ddl (text, text) IS 'This function retrieves DDL of a referential constraint';

REVOKE ALL ON FUNCTION dbms_metadata.get_ref_constraint_ddl FROM PUBLIC;

----
-- DBMS_METADATA.GET_TRIGGER_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_trigger_ddl(schema_name text, trigger_name text)
RETURNS text AS
$$
DECLARE
    trigger_def text;
    l_sqlterminator_guc boolean;
BEGIN
    IF schema_name IS NULL THEN
        RAISE EXCEPTION 'schema cannot be null for type TRIGGER';
    END IF;

    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT pg_get_triggerdef(t.oid)
    INTO STRICT trigger_def
    FROM pg_trigger t
    JOIN pg_class c ON t.tgrelid = c.oid
    JOIN pg_namespace n ON c.relnamespace = n.oid
    WHERE t.tgname = trigger_name
      AND n.nspname = schema_name;

    IF l_sqlterminator_guc THEN
        trigger_def := concat(trigger_def, ';');
    END IF;
    RETURN trigger_def;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE EXCEPTION 'Trigger with name % not found in schema %', trigger_name, schema_name;
    WHEN TOO_MANY_ROWS THEN
        /* In postgres there can be duplicate trigger names defined in one schema, as long as they belong to different tables
           So we need to check and error out if the trigger name is duplicated */
        RAISE EXCEPTION 'Duplicate triggers found with name % in schema %', trigger_name, schema_name;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_trigger_ddl (text, text) IS 'This function retrieves DDL of a trigger';

REVOKE ALL ON FUNCTION dbms_metadata.get_trigger_ddl FROM PUBLIC;

CREATE OR REPLACE FUNCTION dbms_metadata.get_type_ddl(schema_name text, type_name text)
RETURNS text AS $$
DECLARE
    l_oid oid;
    l_schema_name text;
    l_type_name text;
    l_create_statement text;
    l_attribute_list text;
    l_attribute record;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT dbms_metadata.get_object_oid('TYPE', schema_name, type_name) INTO l_oid;

    SELECT n.nspname, c.relname INTO STRICT l_schema_name, l_type_name
    FROM pg_class c
    JOIN pg_namespace n ON c.relnamespace = n.oid
    WHERE c.oid = l_oid
        AND c.relkind = 'c';

    FOR l_attribute IN
        SELECT quote_ident(a.attname) as attname, format_type(a.atttypid, a.atttypmod) AS format_type
        FROM pg_attribute a
        JOIN pg_class c ON a.attrelid = c.oid
        WHERE c.oid = l_oid
            AND c.relkind = 'c'
            AND a.attnum > 0
        ORDER BY a.attnum
    LOOP
        l_attribute_list := concat(l_attribute_list, ' ', l_attribute.attname, ' ', l_attribute.format_type, ',');
    END LOOP;

    -- Construct the CREATE TYPE statement
    IF l_attribute_list IS NULL THEN
        RAISE EXCEPTION 'Type % does not exist in schema %.', type_name, schema_name;
    ELSE
        l_attribute_list := TRIM(TRAILING ',' FROM l_attribute_list);
        l_create_statement := concat('CREATE TYPE ', quote_ident(l_schema_name), '.', quote_ident(l_type_name), ' AS (', l_attribute_list, ')');
        IF l_sqlterminator_guc THEN
            l_create_statement := concat(l_create_statement, ';');
        END IF;
    END IF;

    RETURN l_create_statement;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION 'Type % does not exist. Please provide schema name.', type_name;
        ELSE
            RAISE EXCEPTION 'Type % does not exist in schema %', type_name, schema_name;
        END IF;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_type_ddl (text, text) IS 'This function retrieves DDL of a user defined type';

REVOKE ALL ON FUNCTION dbms_metadata.get_type_ddl FROM PUBLIC;

CREATE OR REPLACE FUNCTION dbms_metadata.get_enum_ddl(schema_name text, enum_name text)
RETURNS text AS $$
DECLARE
    l_oid oid;
    l_create_statement text;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT dbms_metadata.get_object_oid('ENUM', schema_name, enum_name) INTO l_oid;

    -- Qualify the enum with its schema when a schema is provided so that the
    -- output does not depend on the search_path; otherwise use format_type().
    WITH enum_values AS (
    SELECT
        CASE WHEN schema_name IS NULL THEN format_type(t.oid, -1)
             ELSE quote_ident(n.nspname) || '.' || quote_ident(t.typname)
        END AS enumname,
        string_agg(quote_literal(e.enumlabel), ', ' ORDER BY e.enumsortorder) AS enumvalues
    FROM
        pg_enum e
        INNER JOIN pg_type t ON t.oid = e.enumtypid
        INNER JOIN pg_namespace n ON n.oid = t.typnamespace
    WHERE
        e.enumtypid = l_oid
    GROUP BY enumname
    )
    SELECT 'CREATE TYPE ' || ev.enumname || ' AS ENUM (' || ev.enumvalues || ')'
    INTO STRICT l_create_statement
    FROM enum_values ev;

    IF l_sqlterminator_guc THEN
        l_create_statement := concat(l_create_statement, ';');
    END IF;
    RETURN l_create_statement;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION 'Enum % does not exist. Please provide schema name.', enum_name;
        ELSE
            RAISE EXCEPTION 'Enum % does not exist in schema %', enum_name, schema_name;
        END IF;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_enum_ddl (text, text) IS 'This function retrieves DDL of an enum';

REVOKE ALL ON FUNCTION dbms_metadata.get_enum_ddl FROM PUBLIC;

------------------------------------------------------------------------------
-- DBMS_METADATA.GET_DEPENDENT_DDL utility functions
------------------------------------------------------------------------------

----
-- DBMS_METADATA.GET_SEQUENCE_DDL_OF_TABLE
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_sequence_ddl_of_table (schema_name text, table_name text)
    RETURNS text
    AS $$
DECLARE
    l_oid oid;
    l_seq_rec text;
    l_sequences text;
    l_return text;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    SELECT dbms_metadata.get_object_oid('TABLE', schema_name, table_name) INTO l_oid;

    -- Get the CREATE SEQUENCE statements
    --     for all the sequences belonging to the table
    FOR l_seq_rec IN (
        SELECT
            'CREATE SEQUENCE ' || quote_ident(seq.schemaname) || '.' || quote_ident(seq.sequencename) || ' START WITH ' || seq.start_value || ' INCREMENT BY ' || seq.increment_by || ' MINVALUE ' || seq.min_value || ' MAXVALUE ' || seq.max_value || ' CACHE ' || seq.cache_size || ' ' || CASE WHEN seq.CYCLE IS TRUE THEN
                'CYCLE'
            ELSE
                'NO CYCLE'
            END || CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END
        FROM
            pg_class s
            JOIN pg_namespace sn ON sn.oid = s.relnamespace
            JOIN pg_depend d ON d.refobjid = s.oid
                AND d.refclassid = 'pg_class'::regclass
            JOIN pg_attrdef ad ON ad.oid = d.objid
                AND d.classid = 'pg_attrdef'::regclass
            JOIN pg_attribute col ON col.attrelid = ad.adrelid
                AND col.attnum = ad.adnum
            JOIN pg_class tbl ON tbl.oid = ad.adrelid
            JOIN pg_namespace ts ON ts.oid = tbl.relnamespace
            JOIN pg_sequences seq ON seq.schemaname = sn.nspname
                AND seq.sequencename = s.relname
        WHERE
            s.relkind = 'S'
            AND tbl.relkind in ('r', 'p')
            AND d.deptype IN ('a', 'n')
            AND tbl.oid = l_oid)
            LOOP
                IF l_sequences IS NULL THEN
                    l_sequences := concat(l_seq_rec, chr(10));
                ELSE
                    l_sequences := concat(l_sequences, l_seq_rec, chr(10));
                END IF;
            END LOOP;

    IF l_sequences IS NULL THEN
        RAISE EXCEPTION 'specified object of type SEQUENCE not found';
    END IF;
    -- Return the CREATE SEQUENCE statements to the DDL Output
    l_return := concat(l_sequences || chr(10));
    -- Return the final Sequences DDL prepared
    RETURN l_return;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_sequence_ddl_of_table (text, text) IS 'This function retrieves DDL of all dependent sequences on provided table';

REVOKE ALL ON FUNCTION dbms_metadata.get_sequence_ddl_of_table FROM PUBLIC;

----
-- DBMS_METADATA.GET_CONSTRAINTS_DDL_OF_TABLE
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_constraints_ddl_of_table (
    schema_name text,
    table_name text
) RETURNS text
    AS $$
DECLARE
    l_oid oid;
    l_schema_name text;
    l_table_name text;
    l_const_rec record;
    l_constraints text;
    l_return text;
    l_check_con_ddls text := '';
    l_constraint_rec record;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    -- Getting the OID of the table
    SELECT dbms_metadata.get_object_oid('TABLE', schema_name, table_name) INTO l_oid;

    SELECT n.nspname, c.relname INTO STRICT l_schema_name, l_table_name
    FROM pg_class c
    JOIN pg_namespace n ON c.relnamespace = n.oid
    WHERE c.oid = l_oid
        AND c.relkind in ('r', 'p');

    -- Get Constraints Definitions
    FOR l_const_rec IN (
        SELECT
            c2.relname,
            i.indisprimary,
            i.indisunique,
            i.indisclustered,
            i.indisvalid,
            pg_catalog.pg_get_indexdef(i.indexrelid, 0, TRUE),
            pg_catalog.pg_get_constraintdef(con.oid, TRUE),
            contype,
            condeferrable,
            condeferred,
            c2.reltablespace,
            conname
        FROM
            pg_catalog.pg_class c,
            pg_catalog.pg_class c2,
            pg_catalog.pg_index i
        LEFT JOIN pg_catalog.pg_constraint con ON (conrelid = i.indrelid
                AND conindid = i.indexrelid
                AND contype IN ('p', 'u', 'x', 'f'))
    WHERE
        c.oid = l_oid
        AND c.relkind in ('r', 'p')
        AND c.oid = i.indrelid
        AND i.indexrelid = c2.oid
    ORDER BY
        i.indisprimary DESC,
        i.indisunique DESC,
        c2.relname)
        LOOP
            IF l_const_rec.contype IS NOT NULL THEN
                l_constraints := concat(l_constraints, format('ALTER TABLE %I.%I ADD CONSTRAINT %I ', l_schema_name, l_table_name, l_const_rec.conname), l_const_rec.pg_get_constraintdef, CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END, chr(10));
            END IF;
        END LOOP;

    -- Get check constraints
    FOR l_constraint_rec IN (
        SELECT pg_get_constraintdef(c.oid) AS constraint_def
        FROM pg_constraint c
        JOIN pg_class t ON c.conrelid = t.oid
        WHERE t.oid = l_oid
            AND t.relkind in ('r', 'p')
            AND c.contype = 'c'
    ) LOOP
        l_check_con_ddls := l_check_con_ddls || E'ALTER TABLE ' || quote_ident(l_schema_name) || '.' || quote_ident(l_table_name) || ' ADD ' || l_constraint_rec.constraint_def || CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END || E'\n';
    END LOOP;

    l_return := l_constraints || chr(10) || l_check_con_ddls;

    IF l_return IS NULL THEN
        RAISE EXCEPTION 'specified object of type CONSTRAINT not found';
    END IF;

    -- Return the final DDL prepared
    RETURN l_return;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        IF schema_name IS NULL THEN
            RAISE EXCEPTION 'Table with name % not found. Please provide schema name.', table_name;
        ELSE
            RAISE EXCEPTION 'Table with name % not found in schema %', table_name, schema_name;
        END IF;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_constraints_ddl_of_table (text, text) IS 'This function retrieves DDL of all constraints of provided table';

REVOKE ALL ON FUNCTION dbms_metadata.get_constraints_ddl_of_table FROM PUBLIC;

----
-- DBMS_METADATA.GET_REF_CONSTRAINTS_DDL_OF_TABLE
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_ref_constraints_ddl_of_table (
    schema_name text,
    table_name text
) RETURNS text
    AS $$
DECLARE
    l_oid oid;
    l_const_rec record;
    l_return text;
    l_fkey_rec text;
    l_fkey text;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    -- Getting the OID of the table
    SELECT dbms_metadata.get_object_oid('TABLE', schema_name, table_name) INTO l_oid;

    FOR l_fkey_rec IN (
        SELECT
            'ALTER TABLE ' || quote_ident(nspname) || '.' || quote_ident(relname) || ' ADD CONSTRAINT ' || quote_ident(conname) || ' ' || pg_get_constraintdef(pg_constraint.oid) || CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END
        FROM
            pg_constraint
            INNER JOIN pg_class ON conrelid = pg_class.oid
            INNER JOIN pg_namespace ON pg_namespace.oid = pg_class.relnamespace
        WHERE
            contype = 'f'
            AND pg_class.oid = l_oid
            AND pg_class.relkind in ('r', 'p'))
        LOOP
            IF l_fkey IS NULL THEN
                l_fkey := concat(l_fkey_rec, chr(10));
            ELSE
                l_fkey := concat(l_fkey, l_fkey_rec, chr(10));
            END IF;
        END LOOP;

    IF l_fkey IS NULL THEN
        RAISE EXCEPTION 'specified object of type REF_CONSTRAINT not found';
    END IF;

    l_return := l_fkey;

    -- Return the final DDL prepared
    RETURN l_return;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_ref_constraints_ddl_of_table (text, text) IS 'This function retrieves DDL of all constraints of provided table';

REVOKE ALL ON FUNCTION dbms_metadata.get_ref_constraints_ddl_of_table FROM PUBLIC;

----
-- DBMS_METADATA.GET_INDEXES_DDL_OF_TABLE
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_indexes_ddl_of_table (schema_name text, table_name text)
    RETURNS text
    AS $$
DECLARE
    l_oid oid;
    l_const_rec record;
    l_indexes text;
    l_return text;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    -- Getting the OID of the table
    SELECT dbms_metadata.get_object_oid('TABLE', schema_name, table_name) INTO l_oid;

    -- Get Index Definitions
    FOR l_const_rec IN (
        SELECT
            c2.relname,
            i.indisprimary,
            i.indisunique,
            i.indisclustered,
            i.indisvalid,
            pg_catalog.pg_get_indexdef(i.indexrelid, 0, TRUE),
            pg_catalog.pg_get_constraintdef(con.oid, TRUE),
            contype,
            condeferrable,
            condeferred,
            c2.reltablespace,
            conname
        FROM
            pg_catalog.pg_class c,
            pg_catalog.pg_class c2,
            pg_catalog.pg_index i
        LEFT JOIN pg_catalog.pg_constraint con ON (conrelid = i.indrelid
                AND conindid = i.indexrelid
                AND contype IN ('p', 'u', 'x', 'f'))
    WHERE
        c.oid = l_oid
        AND c.relkind in ('r', 'p')
        AND c.oid = i.indrelid
        AND i.indexrelid = c2.oid
    ORDER BY
        i.indisprimary DESC,
        i.indisunique DESC,
        c2.relname)
        LOOP
            IF l_const_rec.contype IS NULL THEN
                l_indexes := concat(l_indexes, l_const_rec.pg_get_indexdef, CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END, chr(10));
            END IF;
        END LOOP;

    IF l_indexes IS NULL THEN
        RAISE EXCEPTION 'specified object of type INDEX not found';
    END IF;
    l_return := l_indexes;
    -- Return the final DDL prepared
    RETURN l_return;
END;
$$
LANGUAGE PLPGSQL;

COMMENT ON FUNCTION dbms_metadata.get_indexes_ddl_of_table (text, text) IS 'This function retrieves DDL of all indexes of provided table';

REVOKE ALL ON FUNCTION dbms_metadata.get_indexes_ddl_of_table FROM PUBLIC;

----
-- DBMS_METADATA.GET_TRIGGERS_DDL_OF_TABLE
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_triggers_ddl_of_table(schema_name text, table_name text)
RETURNS text AS
$$
DECLARE
    l_oid oid;
    trigger_def text;
    l_return text := '';
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    -- Getting the OID of the table
    SELECT dbms_metadata.get_object_oid('TABLE', schema_name, table_name) INTO l_oid;

    FOR trigger_def IN
        SELECT pg_get_triggerdef(t.oid)
        FROM pg_trigger t
        JOIN pg_class c ON t.tgrelid = c.oid
        WHERE c.oid = l_oid
          AND c.relkind in ('r', 'p')
          AND t.tgisinternal = FALSE -- Exclude system triggers
    LOOP
        l_return := l_return || trigger_def || CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END || E'\n\n';
    END LOOP;

    IF l_return IS NULL OR l_return = '' THEN
        RAISE EXCEPTION 'specified object of type TRIGGER not found';
    END IF;

    RETURN l_return;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_triggers_ddl_of_table (text, text) IS 'This function retrieves DDL of all triggers of provided table';

REVOKE ALL ON FUNCTION dbms_metadata.get_triggers_ddl_of_table FROM PUBLIC;

----
-- DBMS_METADATA.GET_ENUMS_DDL_OF_TABLE
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_enums_ddl_of_table(schema_name text, table_name text)
RETURNS text AS
$$
DECLARE
    l_oid oid;
    enum_def text;
    l_return text := '';
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    -- Getting the OID of the table
    SELECT dbms_metadata.get_object_oid('TABLE', schema_name, table_name) INTO l_oid;

    FOR enum_def IN
        -- Qualify each enum with its own schema when a schema is provided so
        -- that the output does not depend on the search_path.
        WITH tabenum AS (
        SELECT
            CASE WHEN schema_name IS NULL THEN format_type(a.atttypid, a.atttypmod)
                 ELSE quote_ident(n.nspname) || '.' || quote_ident(t.typname)
            END AS enumname,
            string_agg(quote_literal(e.enumlabel), ', ' ORDER BY e.enumsortorder) AS enumvalues
        FROM
            pg_attribute a
            INNER JOIN pg_enum e ON a.atttypid = e.enumtypid
            INNER JOIN pg_type t ON t.oid = a.atttypid
            INNER JOIN pg_namespace n ON n.oid = t.typnamespace
        WHERE
            a.attname NOT IN ('tableoid', 'cmax', 'xmax', 'cmin', 'xmin', 'ctid')
            AND NOT attisdropped
            AND a.attrelid = l_oid
        GROUP BY enumname
        ORDER BY enumname
        )
        SELECT 'CREATE TYPE ' || te.enumname || ' AS ENUM (' || te.enumvalues || ')'
        FROM tabenum te
    LOOP
        l_return := l_return || enum_def || CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END || E'\n\n';
    END LOOP;

    IF l_return IS NULL OR l_return = '' THEN
        RAISE EXCEPTION 'specified object of type ENUM not found';
    END IF;

    RETURN l_return;
END;
$$
LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_enums_ddl_of_table (text, text) IS 'This function retrieves DDL of all enums of provided table';

REVOKE ALL ON FUNCTION dbms_metadata.get_enums_ddl_of_table FROM PUBLIC;

------------------------------------------------------------------------------
-- DBMS_METADATA.GET_GRANTED_DDL utility functions
------------------------------------------------------------------------------

----
-- DBMS_METADATA.GET_GRANTED_ROLES_DDL
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_granted_roles_ddl(grantee text)
RETURNS text AS $$
DECLARE
    l_grant_statements text;
    l_role_info record;
    l_sqlterminator_guc boolean;
BEGIN
    -- Initialize transform params if they have not been set before
    PERFORM dbms_metadata.init_transform_params();

    -- Getting values of transform params
    SELECT current_setting('DBMS_METADATA.SQLTERMINATOR')::boolean INTO l_sqlterminator_guc;

    FOR l_role_info IN
        SELECT r.rolname AS role_name
        FROM pg_roles r
        JOIN pg_auth_members m ON r.oid = m.roleid
        JOIN pg_roles u ON m.member = u.oid
        WHERE u.rolname = grantee
        ORDER BY r.rolname
    LOOP
        l_grant_statements := concat(l_grant_statements, 'GRANT ', quote_ident(l_role_info.role_name), ' TO ', quote_ident(grantee), CASE l_sqlterminator_guc WHEN TRUE THEN ';' ELSE '' END, E'\n');
    END LOOP;
    IF l_grant_statements IS NULL THEN
        RAISE EXCEPTION 'role grant for grantee % not found', grantee;
    END IF;
    RETURN l_grant_statements;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_granted_roles_ddl (text) IS 'This function extracts the SQL statements to recreate roles granted to a specified grantee';

REVOKE ALL ON FUNCTION dbms_metadata.get_granted_roles_ddl FROM PUBLIC;

------------------------------------------------------------------------------
-- Other Utility functions
------------------------------------------------------------------------------

----
-- DBMS_METADATA.GET_OBJECT_OID
----
/*  This function may not return OID of given object type sometimes. For example if TABLE is passed as object_type,
    but actually there is no table with that name, but there is a view. This function will then return oid of the view.
    So object type check must be done after fetting oid from this function. */
CREATE OR REPLACE FUNCTION dbms_metadata.get_object_oid(object_type text, schema_name text, object_name text)
RETURNS oid AS $$
DECLARE
    l_oid oid;
    l_schema_oid oid;
    l_pg_class_objs text[] := ARRAY['TABLE', 'VIEW', 'SEQUENCE', 'INDEX', 'CONSTRAINT', 'REF_CONSTRAINT', 'TYPE'];
    l_pg_proc_objs text[] := ARRAY['PROCEDURE', 'FUNCTION'];
    l_pg_type_objs text[] := ARRAY['ENUM'];
BEGIN
    IF schema_name IS NOT NULL THEN
        SELECT dbms_metadata.get_schema_oid(schema_name) INTO l_schema_oid;
    END IF;

    IF object_type = ANY(l_pg_class_objs) THEN
        IF schema_name IS NULL THEN
            SELECT quote_ident(object_name)::regclass::oid INTO STRICT l_oid;
        ELSE
            SELECT
                oid INTO STRICT l_oid
            FROM
                pg_class
            WHERE
                relname = object_name
                AND relnamespace = l_schema_oid;
        END IF;
    ELSIF object_type = ANY(l_pg_proc_objs) THEN
        IF schema_name IS NULL THEN
            SELECT quote_ident(object_name)::regproc::oid INTO STRICT l_oid;
        ELSE
            SELECT
                oid INTO STRICT l_oid
            FROM
                pg_proc
            WHERE
                proname = object_name
                AND pronamespace = l_schema_oid;
        END IF;
    ELSIF object_type = ANY(l_pg_type_objs) THEN
        IF schema_name IS NULL THEN
            SELECT quote_ident(object_name)::regtype::oid INTO STRICT l_oid;
        ELSE
            SELECT
                oid INTO STRICT l_oid
            FROM
                pg_type
            WHERE
                typname = object_name
                AND typnamespace = l_schema_oid;
        END IF;
    END IF;

    RETURN l_oid;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE EXCEPTION '% % does not exist in schema %', object_type, object_name, schema_name;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_object_oid (text, text, text) IS 'This function returns oid of given object';

REVOKE ALL ON FUNCTION dbms_metadata.get_object_oid FROM PUBLIC;

----
-- DBMS_METADATA.GET_SCHEMA_OID
----
CREATE OR REPLACE FUNCTION dbms_metadata.get_schema_oid(schema_name text)
RETURNS oid AS $$
DECLARE
    l_schema_oid oid;
BEGIN
    SELECT
        oid
    INTO STRICT l_schema_oid
    FROM
        pg_namespace
    WHERE
        nspname = schema_name;

    RETURN l_schema_oid;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE EXCEPTION 'Schema % does not exist', schema_name;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION dbms_metadata.get_schema_oid (text) IS 'This function returns oid of given schema';

REVOKE ALL ON FUNCTION dbms_metadata.get_schema_oid FROM PUBLIC;

------------------------------------------------------------------------------
-- GRANTS
------------------------------------------------------------------------------
GRANT USAGE ON SCHEMA dbms_metadata TO PUBLIC;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA dbms_metadata TO PUBLIC;
