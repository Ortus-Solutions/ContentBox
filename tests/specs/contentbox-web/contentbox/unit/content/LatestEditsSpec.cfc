/**
 * The latest edits shown on the dashboard and on a user's profile
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "Latest edits", () => {
			beforeEach( () => {
				setup();
				contentService = getInstance( "contentService@contentbox" );
				authorService  = getInstance( "authorService@contentbox" );
			} );

			it( "returns content, newest edit first", () => {
				var edits = contentService.getLatestEdits( max = 5 );
				var dates = edits.map( ( content ) => content.getActiveContent().getCreatedDate().getTime() );

				expect( edits ).toHaveLength( 5 );
				for ( var i = 2; i <= dates.len(); i++ ) {
					expect( dates[ i ] ).toBeLTE( dates[ i - 1 ] );
				}
				expect( edits.map( ( content ) => content.getContentID() ).toList() ).toBe(
					listRemoveDuplicates( edits.map( ( content ) => content.getContentID() ).toList() )
				);
			} );

			it( "filters by author, site and published state", () => {
				var author = authorService.retrieveUserByUsername( "lmajano" );
				var siteID = getInstance( "siteService@contentbox" ).getDefaultSite().getSiteID();
				var edits  = contentService.getLatestEdits(
					author      = author,
					isPublished = true,
					siteID      = siteID
				);

				expect( edits ).notToBeEmpty();
				for ( var content in edits ) {
					expect( content.getActiveContent().getAuthor().getAuthorID() ).toBe( author.getAuthorID() );
					expect( content.getIsPublished() ).toBeTrue();
					expect( content.getSite().getSiteID() ).toBe( siteID );
				}
			} );

			it( "renders in the dashboard widgets, which the profile page shares", () => {
				var securityService = getInstance( "securityService@contentbox" );
				var events          = [ "dashboard.latestSystemEdits", "dashboard.latestUserDrafts" ];
				for ( var name in events ) {
					setup();
					securityService.login( authorService.retrieveUserByUsername( "lmajano" ), true );
					var context = execute( event = "contentbox-admin:#name#", renderResults = false );
					var viewlet = context.getPrivateValue( "latestEditsViewlet", context.getPrivateValue( "latestDraftsViewlet", "" ) );
					expect( viewlet ).toInclude( "<table", name );
					securityService.logout();
				}
			} );

			it( "can be asked for every site", () => {
				expect( contentService.getLatestEdits( siteID = "" ) ).notToBeEmpty();
			} );
		} );
	}

}
