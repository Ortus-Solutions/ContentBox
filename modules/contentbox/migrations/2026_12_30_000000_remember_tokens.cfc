/**
 * Server side records for "remember me" and two factor trusted devices
 */
component {

	// Include Utils
	include template="./util/MigrationUtils.cfm";

	function up( schema, qb ) {
		// PostgreSQL needs a lowercase grammar, stop early with a clear message if it is missing
		requireLowercaseGrammarOnPostgreSQL( schema );

		if ( !schema.hasTable( "cb_rememberToken" ) ) {
			schema.create(
				"cb_rememberToken",
				( table ) => {
					table.string( "rememberTokenID", 36 ).primaryKey();
					table.dateTime( "createdDate" );
					table.dateTime( "modifiedDate" );
					table.boolean( "isDeleted" ).default( false );
					table.string( "token", 64 ).unique();
					table.string( "tokenType", 20 );
					table.dateTime( "expiration" );
					table.dateTime( "lastUsed" ).nullable();
					table.string( "FK_authorID", 36 );
					table
						.foreignKey( "FK_authorID" )
						.references( "authorID" )
						.onTable( "cb_author" )
						.onDelete( "CASCADE" );
					table.index( [ "FK_authorID" ], "idx_rememberTokenAuthor" );
					table.index( [ "expiration" ], "idx_rememberTokenExpiration" );
				}
			);
		}
	}

	function down( schema, qb ) {
		schema.dropIfExists( "cb_rememberToken" );
	}

}
