<cfscript>
	/**
	 * This utility file is a collection of migration utilities that ContentBox will use
	 */

	/**
	 * Get a new java based UUID
	 */
	function getUUID() {
		if ( isNull( variables.uuidLib ) ) {
			variables.uuidLib = createObject( "java", "java.util.UUID" );
		}
		return variables
			.uuidLib
			.randomUUID()
			.toString();
	}

	/**
	 * Is the default datasource a SQLite database?
	 */
	boolean function isSQLite() {
		dbinfo name="local.dbVersion" type="version";
		return findNoCase( "sqlite", dbVersion.database_productname ) > 0;
	}

	/**
	 * Is the default datasource a PostgreSQL database?
	 */
	boolean function isPostgreSQL() {
		dbinfo name="local.dbVersion" type="version";
		return findNoCase( "postgresql", dbVersion.database_productname ) > 0;
	}

	/**
	 * On PostgreSQL, stop unless the migrations run with a grammar that lowercases identifiers.
	 *
	 * qb quotes every identifier it creates, and ContentBox queries use the same names unquoted, which PostgreSQL
	 * folds to lowercase. Without a lowercase grammar the tables and columns are created mixed case and the site
	 * cannot find them, with errors like `column fk_siteid does not exist`. This checks what the active grammar
	 * actually does to a mixed case name instead of trusting a class name. Does nothing on other databases.
	 * Call it first in every migration that creates or alters tables, as long as PostgreSQL is supported.
	 *
	 * @schema The qb schema builder passed to the migration
	 *
	 * @throws ContentBox.PostgreSQLGrammarRequired
	 */
	function requireLowercaseGrammarOnPostgreSQL( required schema ) {
		if ( !isPostgreSQL() ) {
			return;
		}
		var wrapped = arguments.schema.getGrammar().wrapValue( "ContentBoxCheck" );
		// compare() is case sensitive, unlike the != operator
		if ( compare( wrapped, lCase( wrapped ) ) != 0 ) {
			throw(
				type    = "ContentBox.PostgreSQLGrammarRequired",
				message = "These migrations are running on PostgreSQL without a lowercase qb grammar, so tables and columns would be created in mixed case and ContentBox could not find them.",
				detail  = "Set DB_GRAMMAR=PostgresLowercaseGrammar@contentbox-cli in your .env (it needs the contentbox-cli module, see .env.template), and keep it set for the life of the database. `contentbox install` does this for PostgreSQL installs."
			);
		}
	}

	/**
	 * Is the current database MySQL or MariaDB?
	 * VERSION() exists on those and on PostgreSQL (which reports "PostgreSQL"), and fails on MSSQL and Oracle.
	 */
	boolean function isMySQLFamily() {
		try {
			return !findNoCase( "postgresql", queryExecute( "SELECT VERSION() AS v" ).v[ 1 ] );
		} catch ( any e ) {
			return false;
		}
	}

	/**
	 * Verify if a table has a column or not
	 *
	 * @targetTable The table to check
	 * @targetcolumn The column to check
	 */
	boolean function hasColumn( targetTable, targetColumn ) {

		// SQLite has no information_schema and dbinfo fails on its CURRENT_TIMESTAMP defaults
		if ( isSQLite() ) {
			if ( !reFind( "^[A-Za-z0-9_]+$", arguments.targetTable ) ) {
				return false;
			}
			var columns = queryExecute( "PRAGMA table_info(#arguments.targetTable#)" );
			for ( var thisColumn in columns ) {
				if ( compareNoCase( thisColumn.name, arguments.targetColumn ) == 0 ) {
					return true;
				}
			}
			return false;
		}

		try{
			// Use information_schema directly so the check is dialect-safe (cfdbinfo lowercases
			// table names which breaks on PostgreSQL). Compare names case-insensitively, like the
			// dbinfo fallback below: callers pass camel-case names ("FK_siteID") while PostgreSQL
			// stores unquoted or lowercased identifiers in lowercase ("fk_siteid").
			// On MySQL/MariaDB a schema is a database and information_schema lists every database on the server,
			// so restrict to the current one. PostgreSQL and MSSQL only expose the current database already.
			var schemaFilter = isMySQLFamily() ? " AND table_schema = DATABASE()" : "";
			var result = queryExecute(
				"SELECT 1 FROM information_schema.columns WHERE lower(table_name) = lower(:tableName) AND lower(column_name) = lower(:columnName)#schemaFilter#",
				{
					tableName  : arguments.targetTable,
					columnName : arguments.targetColumn
				}
			)
			return result.recordCount > 0
		} catch ( any e ) {
			// If not, fall back to the this method.
			// Check for column created
			dbinfo name ="local.qSettingColumns" type ="columns" table="#arguments.targetTable#";

			if (
				qSettingColumns.filter(
							( thisRow ) => {
								return thisRow.column_name == targetColumn;
							}
						)// systemOutput( thisRow, true );

						.recordCount >
					0
			) {
				return true
			}
			return false
		}
	}

	/**
	 * Verify if a column accepts NULL values
	 *
	 * @targetTable The table to check
	 * @targetcolumn The column to check
	 *
	 * @return False if the column is NOT NULL or does not exist
	 */
	boolean function isColumnNullable( required string targetTable, required string targetColumn ) {
		// SQLite has no information_schema
		if ( isSQLite() ) {
			if ( !reFind( "^[A-Za-z0-9_]+$", arguments.targetTable ) ) {
				return false;
			}
			for ( var thisColumn in queryExecute( "PRAGMA table_info(#arguments.targetTable#)" ) ) {
				if ( compareNoCase( thisColumn.name, arguments.targetColumn ) == 0 ) {
					return thisColumn.notnull == 0;
				}
			}
			return false;
		}

		try {
			// Same scope and case rules as hasColumn()
			var schemaFilter = isMySQLFamily() ? " AND table_schema = DATABASE()" : "";
			var result = queryExecute(
				"SELECT is_nullable AS nullability FROM information_schema.columns WHERE lower(table_name) = lower(:tableName) AND lower(column_name) = lower(:columnName)#schemaFilter#",
				{
					tableName  : arguments.targetTable,
					columnName : arguments.targetColumn
				}
			);
			return result.recordCount > 0 && result.nullability[ 1 ] == "YES";
		} catch ( any e ) {
			// No information_schema, Oracle for example
			dbinfo name="local.qTableColumns" type="columns" table="#arguments.targetTable#";
			for ( var thisColumn in qTableColumns ) {
				if ( compareNoCase( thisColumn.column_name, arguments.targetColumn ) == 0 ) {
					return thisColumn.is_nullable == "YES";
				}
			}
			return false;
		}
	}

	/**
	 * Generate a list of indexes from the database
	 *
	 * @schemaName     The name of database
	 * @tableName      The name of table from database
	 * @indexName      The index name to search
	 * @qb             QB instance
	 * @selectOptions  The Index columns that we need to show
	 *
	 * @return array with database index information
	 **/
	array function listIndexesFromSchema(
		required string schemaName,
		required string tableName,
		required string indexName,
		required qb,
		string selectOptions = "index_name"
	) {
		return qb
			.select( arguments.selectOptions )
			.distinct()
			.from( "information_schema.statistics" )
			.where( "table_schema", arguments.schemaName )
			.where( "table_name", arguments.tableName )
			.where(
				"index_name",
				"like",
				"%#indexName#%"
			)
			.get();
	}

	/**
	 * Drop indexes fron database
	 *
	 * @indexes   The Array of indexes to delete
	 * @schema    The schema instance from QB
	 * @tableName  The name of table from database
	 *
	 * @return void
	 **/
	function dropIndexesFromSchema(
		required array indexes,
		required schema,
		required string tableName
	) {
		indexes.each(
				( index ) => {
					schema.alter(
							"#tableName#",
							function( table ) {
								table.dropConstraint( table.index( [], "#index.index_name#" ) );
							}
						);
				}
			);
	}

	/**
	 * Add permission for a specific role
	 *
	 * @query   The query instance from QB
	 * @roleId  The roleId
	 * @permission  The permission name
	 *
	 * @return void
	 **/
	function addPermissionToRole( query, roleId, permission ) {
		var permissionId = arguments
			.query
			.newQuery()
			.select( "permissionID" )
			.from( "cb_permission" )
			.where( "permission", arguments.permission )
			.first().permissionId;
		arguments
			.query
			.newQuery()
			.from( "cb_rolePermissions" )
			.insert(
				{
					"FK_roleID"      : arguments.roleId,
					"FK_permissionID": permissionId
				}
			);
	}

	/**
	 * Remove permission for a specific role
	 *
	 * @query   The query instance from QB
	 * @roleId  The roleId
	 * @permission  The permission name
	 *
	 * @return void
	 **/
	function removePermissionFromRole( query, roleId, permission ) {
		var permissionId = arguments
			.query
			.newQuery()
			.select( "permissionID" )
			.from( "cb_permission" )
			.where( "permission", arguments.permission )
			.first().permissionId;
		arguments
			.query
			.newQuery()
			.from( "cb_rolePermissions" )
			.where( "FK_roleID", arguments.roleId )
			.andWhere( "FK_permissionID", permissionId )
			.delete();
	}

	/**
	 * Remove a permission from the system
	 *
	 * @query QB
	 * @permission A slug or a list of slugs or an array of permissions
	 */
	function removePermission( query, permission ) {
		if ( isSimpleValue( arguments.permission ) ) {
			arguments.permission = listToArray( arguments.permission );
		}
		arguments
			.query
			.newQuery()
			.from( "cb_permissions" )
			.whereIn( "permission", arguments.permission )
			.delete();
	}

	/**
	 * Is the current database MySQL 8+?
	 * The utf8mb4_0900_* collations only exist there (not on MariaDB, PostgreSQL, MSSQL or Oracle).
	 */
	boolean function isMySQL8() {
		try {
			var version = queryExecute( "SELECT VERSION() AS v" ).v[ 1 ];
			return !findNoCase( "mariadb", version ) && reFind( "^(8|9)\.", version ) > 0;
		} catch ( any e ) {
			return false;
		}
	}

	/**
	 * Columns that are matched against user supplied input and must NOT use an accent-insensitive collation.
	 * Why: with utf8mb4_0900_ai_ci (the MySQL 8 default) `bennadel@gmaíl.com` equals `bennadel@gmail.com`,
	 * which can log an attacker into someone else's account.
	 * - as_ci : accent sensitive, case insensitive (emails, usernames)
	 * - bin   : byte for byte (password hashes, tokens)
	 *
	 * @see https://www.bennadel.com/blog/4948-fixing-a-vulnerability-in-my-user-lookup-logic-in-coldfusion.htm
	 */
	array function getSensitiveColumnCollations() {
		var as_ci = "utf8mb4_0900_as_ci";
		var bin   = "utf8mb4_0900_bin";
		return [
			{ table : "cb_author", column : "email", type : "varchar(255)", nullable : false, collation : as_ci },
			{ table : "cb_author", column : "username", type : "varchar(100)", nullable : false, collation : as_ci },
			{ table : "cb_author", column : "password", type : "varchar(100)", nullable : false, collation : bin },
			{ table : "cb_comment", column : "authorEmail", type : "varchar(255)", nullable : false, collation : as_ci },
			{ table : "cb_subscribers", column : "subscriberEmail", type : "varchar(255)", nullable : false, collation : as_ci },
			{ table : "cb_subscribers", column : "subscriberToken", type : "varchar(255)", nullable : false, collation : bin },
			{ table : "cb_subscriptions", column : "subscriptionToken", type : "varchar(255)", nullable : false, collation : bin },
			{ table : "cb_loginAttempts", column : "value", type : "varchar(255)", nullable : false, collation : as_ci },
			{ table : "cb_content", column : "passwordProtection", type : "varchar(100)", nullable : true, collation : bin }
		];
	}

	/**
	 * Apply the strict collations to the sensitive columns. MySQL 8+ only, a no-op everywhere else.
	 * Safe to run repeatedly and only ever makes comparisons stricter, so it cannot create duplicates.
	 *
	 * @targetTable Only harden the columns of this table, leave empty for all tables
	 */
	function hardenSensitiveCollations( string targetTable = "" ) {
		if ( !isMySQL8() ) {
			return;
		}
		getSensitiveColumnCollations()
			.filter( ( item ) => !len( targetTable ) || item.table == targetTable )
			.each( ( item ) => {
				// Skip tables or columns this install does not have
				if ( !hasColumn( item.table, item.column ) ) {
					return;
				}
				var nullability = item.nullable ? "NULL" : "NOT NULL";
				queryExecute(
					"ALTER TABLE `#item.table#` MODIFY `#item.column#` #item.type# CHARACTER SET utf8mb4 COLLATE #item.collation# #nullability#"
				);
				systemOutput( "√ - Collation #item.collation# set on #item.table#.#item.column#", true );
			} );
	}
</cfscript>
