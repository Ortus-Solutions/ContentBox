component {

	function up( schema, query ) {
		schema.create(
				"cb_contentVersion",
				function( table ) {
					table.string( "contentVersionID", 36 ).primaryKey();
					table.datetime( "createdDate" ).withCurrent();
					table.datetime( "modifiedDate" ).withCurrent();
					table.boolean( "isDeleted" ).default( false );

					table.longText( "content" );
					table.longText( "changelog" ).nullable();
					table.integer( "version" ).default( 1 );
					table.boolean( "isActive" ).default( true );

					table.string( "FK_authorID", 36 );
					table
						.foreignKey( "FK_authorID" )
						.references( "authorID" )
						.onTable( "cb_author" );
					table.string( "FK_contentID", 36 );
					table
						.foreignKey( "FK_contentID" )
						.references( "contentID" )
						.onTable( "cb_content" );

					table.index( [ "version"], "idx_version" );
					table.index( [ "isActive"], "idx_activeContentVersion" );
					table.index( [ "FK_contentID", "isActive"], "idx_contentVersions" );
					// idx_content_isActive is created by the 2022_10_14 Slow-Admin-Search migration. It used to be created here too, on the same
					// column as idx_activeContentVersion, and Oracle refuses a second index on the same column list (ORA-01408)
				}
			);
	}

	function down( schema, query ) {

	}

}