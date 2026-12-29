component extends="tests.resources.BaseApiTest" {

	property name="siteService" inject="siteService@contentbox";
	property name="entryService" inject="entryService@contentbox";
	property name="commentService" inject="commentService@contentbox";

	function beforeAll(){
		super.beforeAll();
		variables.loggedInData = loginUser();
	}

	function run( testResults, testBox ){
		describe( "Comments API Suite", () => {
			beforeEach( () => {
				setup();
				variables.loggedInData = loginUser();
			} );

			it( "queues a new comment for moderation, whatever the caller sends", () => {
				var entry = variables.entryService.findWhere( { site : getDefaultSite(), isPublished : true } );
				var text  = "api-comment-#createUUID()#";

				var event = this.post(
					"/cbapi/v1/sites/default/entries/#entry.getContentID()#/comments",
					{
						"content"     : text,
						"author"      : "API Caller",
						"authorEmail" : "caller@example.com",
						"authorURL"   : "https://example.com",
						"authorIP"    : "203.0.113.9",
						"isApproved"  : true
					}
				);
				ormClearSession();
				var comment = variables.commentService.findWhere( { content : text } );

				try {
					expect( event.getResponse() ).toHaveStatus( 200, event.getResponse().getMessagesString() );
					expect( comment.getIsApproved() ).toBeFalse();
					expect( comment.getAuthorIP() ).notToBe( "203.0.113.9" );
					expect( comment.getRelatedContent().getContentID() ).toBe( entry.getContentID() );
				} finally {
					if ( !isNull( comment ) ) {
						variables.commentService.delete( comment );
					}
				}
			} );
		} );
	}

}
