/**
 * Renames mixed-case tables and columns to lowercase on PostgreSQL.
 *
 * Older installs were created by qb with quoted mixed-case names ("FK_siteID"), but ContentBox queries use the
 * same names unquoted and PostgreSQL folds those to lowercase, so the site cannot find them.
 * New installs are created in lowercase by the PostgresLowercaseGrammar that ships with contentbox-cli, this
 * migration fixes existing databases.
 * Run it with the same grammar your later migrations will use (see DB_GRAMMAR in .env.template).
 *
 * It only touches ContentBox tables (the cb_ prefix and the cbsecurity_logs table that ContentBox creates for
 * cbsecurity), other tables in the same schema are left alone.
 * PostgreSQL only, it is skipped on every other database. It is a no-op when everything is already lowercase.
 */
component {

	// Include Utils
	include template="./util/MigrationUtils.cfm";

	function up( schema, qb ) {
		if ( !isPostgreSQL() ) {
			systemOutput( "Skipping lowercase identifiers: the database is not PostgreSQL", true );
			return;
		}
		// Later migrations must keep creating lowercase names, so stop if the grammar is missing
		requireLowercaseGrammarOnPostgreSQL( schema );
		// Columns first, while the tables still have the names they were created with
		queryExecute(
			"
			DO $$
			DECLARE r record;
			BEGIN
				FOR r IN
					SELECT c.table_name, c.column_name
					FROM information_schema.columns c
					JOIN information_schema.tables t
						ON t.table_schema = c.table_schema AND t.table_name = c.table_name AND t.table_type = 'BASE TABLE'
					WHERE c.table_schema = current_schema()
						AND ( c.table_name ILIKE 'cb\_%' OR c.table_name ILIKE 'cbsecurity\_logs' )
						AND c.column_name <> lower( c.column_name )
				LOOP
					EXECUTE format( 'ALTER TABLE %I RENAME COLUMN %I TO %I', r.table_name, r.column_name, lower( r.column_name ) );
				END LOOP;
				FOR r IN
					SELECT table_name
					FROM information_schema.tables
					WHERE table_schema = current_schema()
						AND table_type = 'BASE TABLE'
						AND ( table_name ILIKE 'cb\_%' OR table_name ILIKE 'cbsecurity\_logs' )
						AND table_name <> lower( table_name )
				LOOP
					EXECUTE format( 'ALTER TABLE %I RENAME TO %I', r.table_name, lower( r.table_name ) );
				END LOOP;
			END
			$$
			"
		);
	}

	/**
	 * There is no safe revert, the original mixed-case names are not recorded.
	 */
	function down( schema, qb ) {
	}

}
