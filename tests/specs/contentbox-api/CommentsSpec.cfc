component extends="tests.resources.BaseApiTest" {

	property name="siteService" inject="siteService@contentbox";
	property name="entryService" inject="entryService@contentbox";
	property name="commentService" inject="commentService@contentbox";
	property name="authorService" inject="authorService@contentbox";
	property name="roleService" inject="roleService@contentbox";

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

			describe( "without the COMMENTS_ADMIN permission", () => {
				beforeEach( () => {
					setup();
					entry = variables.entryService.findWhere( { site : getDefaultSite(), isPublished : true } );
					base  = "/cbapi/v1/sites/default/entries/#entry.getContentID()#";

					role = variables.roleService.new( { role : "api-nobody-#createUUID()#", description : "none" } );
					variables.roleService.save( role );
					reader = variables.authorService.new( {
						firstName : "No",
						lastName  : "Body",
						email     : "nobody-#createUUID()#@example.com",
						username  : "nobody#left( createUUID(), 8 )#",
						password  : variables.bCryptHashOfPasswordTest,
						isActive  : true
					} );
					reader.setRole( role );
					variables.authorService.save( reader );

					pending = newComment( false );
					approved = newComment( true );

					var tokens           = variables.jwt.fromUser( reader );
					request.testUserData = { "token" : tokens.access_token, "user" : reader };
					setup();
				} );

				afterEach( () => {
					ormClearSession();
					for ( var item in [ pending, approved ] ) {
						variables.commentService.delete( variables.commentService.get( item.getCommentID() ) );
					}
					variables.authorService.delete( variables.authorService.get( reader.getAuthorID() ) );
					variables.roleService.delete( variables.roleService.get( role.getRoleID() ) );
					variables.loggedInData = loginUser();
				} );

				it( "lists only approved comments, without email or IP", () => {
					var event = this.get( "#base#/comments", { isApproved : false, includes : "authorEmail,authorIP" } );
					var data  = event.getResponse().getData();

					expect( event.getResponse() ).toHaveStatus( 200, event.getResponse().getMessagesString() );
					var contents = data.map( ( item ) => arguments.item.content );
					expect( contents ).toInclude( approved.getContent() ).notToInclude( pending.getContent() );
					for ( var item in data ) {
						expect( item ).notToHaveKey( "authorEmail" ).notToHaveKey( "authorIP" );
					}
				} );

				it( "shows an approved comment without email or IP, and hides a pending one", () => {
					var event = this.get( "#base#/comments/#approved.getCommentID()#", { ignoreDefaults : true, includes : "content,authorEmail,authorIP" } );
					expect( event.getResponse() ).toHaveStatus( 200, event.getResponse().getMessagesString() );
					expect( event.getResponse().getData() ).notToHaveKey( "authorEmail" ).notToHaveKey( "authorIP" );

					setup();
					var event = this.get( "#base#/comments/#pending.getCommentID()#" );
					expect( event.getResponse() ).toHaveStatus( 404 );
				} );

				it( "cannot pull comments through the content endpoints", () => {
					var queries = [
						{ ignoreDefaults : true, includes : "title,comments,activeContent" },
						{ includes : "comments,parent.comments,relatedContent.Comments:notes" }
					];
					// With a login that lacks the permission, and with no login at all
					for ( var anonymous in [ false, true ] ) {
						for ( var route in [ base, "/cbapi/v1/sites/default/entries" ] ) {
							for ( var params in queries ) {
								setup();
								if ( anonymous ) {
									structDelete( request, "testUserData" );
									getRequestContext().removeValue( "x-auth-token" );
									variables.securityService.logout();
								}
								var event = this.get( route, duplicate( params ) );
								expect( serializeJSON( event.getResponse().getData() ) ).notToInclude( pending.getContent() );
							}
						}
					}
				} );
			} );
		} );
	}

	private function newComment( required boolean approved ){
		var comment = variables.commentService.new( {
			content        : "api-private-#createUUID()#",
			author         : "Visitor",
			authorEmail    : "visitor@example.com",
			authorIP       : "203.0.113.9",
			isApproved     : arguments.approved
		} );
		comment.setAuthorIP( "203.0.113.9" );
		comment.setIsApproved( arguments.approved );
		comment.setRelatedContent( variables.entryService.findWhere( { site : getDefaultSite(), isPublished : true } ) );
		return variables.commentService.save( comment );
	}

}
