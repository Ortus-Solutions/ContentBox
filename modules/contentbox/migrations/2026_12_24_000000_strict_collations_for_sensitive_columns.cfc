/**
 * Accent-sensitive collations for emails and usernames, binary collations for password hashes and tokens.
 *
 * Under the MySQL 8 default (utf8mb4_0900_ai_ci) `bennadel@gmaíl.com` matches `bennadel@gmail.com`, so a
 * look-up by email or username can resolve to another user's account.
 * New installs get this from the install migration, this migration fixes existing databases.
 *
 * MySQL 8+ only, it is skipped on MariaDB and any other database.
 *
 * @see https://www.bennadel.com/blog/4948-fixing-a-vulnerability-in-my-user-lookup-logic-in-coldfusion.htm
 */
component {

	// DI
	property name="migrationService" inject="MigrationService@cfmigrations";
	// Include Utils
	include template="./util/MigrationUtils.cfm";

	function up( schema, qb ) {
		if ( !isMySQL8() ) {
			systemOutput( "Skipping strict collations: the database is not MySQL 8+", true );
			return;
		}
		hardenSensitiveCollations();
	}

	/**
	 * There is no safe revert: the previous collation depends on how the database was created.
	 */
	function down( schema, qb ) {
	}

}
