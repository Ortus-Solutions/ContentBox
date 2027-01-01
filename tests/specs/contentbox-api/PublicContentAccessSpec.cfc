/**
 * Verifies anonymous (unauthenticated) access to the ContentBox API's read-only
 * content endpoints (entries, pages, contentStore): index/show are publicly
 * reachable for content that is already publicly live on the front-end site,
 * while draft/unpublished content and all write actions remain blocked.
 */
component extends="tests.resources.BaseApiTest" {
	property name="siteService" inject="siteService@contentbox";

	property name="authorService" inject="authorService@contentbox";

	property name="entryService" inject="entryService@contentbox";

	property name="pageService" inject="pageService@contentbox";

	property name="contentStoreService" inject="contentStoreService@contentbox";

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll() {
		super.beforeAll();
		// Make absolutely sure no auth token carries over from a previously run spec bundle
		// within the same physical request: this suite must run fully anonymous.
		structDelete( request, "testUserData" );
	}

	function afterAll() {
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run( testResults, testBox ) {
		describe(
			"Public (Anonymous) Content API Access",
			() => {
				beforeEach(
					( currentSpec ) => {
						// Setup as a new ColdBox request for this suite, VERY IMPORTANT.
						setup();
					}
				);

				story(
					"I want to anonymously read published entries",
					() => {
						given(
							"no authentication and a published entry",
							() => {
								then(
									"I can list them via index",
									() => {
										var event = this.get( "/cbapi/v1/sites/default/entries" );
										expect( event.getResponse() ).toHaveStatus( 200,
												event.getResponse().getMessagesString() );
										expect( event.getResponse().getData() ).toBeArray().notToBeEmpty();
									}
								);

								then(
									"I can view it via show using its slug",
									() => {
										// Not relying on the seeded "disk-queues-77caf" fixture: it's
										// touched by several other specs (creates/edits that reference
										// its slug for uniqueness checks), and on Adobe CF it has been
										// observed coming out of that non-visible to anonymous callers.
										// Use a disposable published entry instead.
										var authorCriteria = { username: variables.testAdminUsername };
										var oAuthor = variables.authorService.findWhere( authorCriteria );
										var oEntry = variables.entryService.new(
												{
													title        : "anon-published-entry",
													slug         : "anon-published-entry",
													isPublished  : true,
													publishedDate: dateAdd( "d", -1, now() ),
													site         : variables.siteService.getDefaultSite(),
													creator      : oAuthor
												}
											);
										oEntry.addNewContentVersion(
												content   = "publicly visible content",
												changelog = "published fixture for anonymous API access test",
												author    = oAuthor
											);
										oEntry = variables.entryService.save( oEntry );

										try {
											var event = this.get( "/cbapi/v1/sites/default/entries/#oEntry.getContentID()#" );
											expect( event.getResponse() ).toHaveStatus( 200,
													event.getResponse().getMessagesString() );
											expect( event.getResponse().getData().slug ).toBe( "anon-published-entry" );
										} finally {
											variables.entryService.delete( oEntry );
										}
									}
								);
							}
						);

						given(
							"no authentication and a draft (unpublished) entry",
							() => {
								then(
									"show returns a 404, never the draft content",
									() => {
										// Not wrapped in withRollback(): the simulated this.get() request
										// runs its own ORM session/transaction and cannot see an uncommitted
										// row, which would make this pass for the wrong reason (invisible,
										// not correctly filtered). Commit for real and clean up after.
										var authorCriteria = { username: variables.testAdminUsername };
										var oAuthor = variables.authorService.findWhere( authorCriteria );
										var oDraft = variables.entryService.new(
												{
													title      : "anon-draft-entry",
													slug       : "anon-draft-entry",
													isPublished: false,
													site       : variables.siteService.getDefaultSite(),
													creator    : oAuthor
												}
											);
										oDraft.addNewContentVersion(
												content   = "should never be publicly visible",
												changelog = "draft fixture for anonymous API access test",
												author    = oAuthor
											);
										oDraft = variables.entryService.save( oDraft );

										try {
											var event = this.get( "/cbapi/v1/sites/default/entries/#oDraft.getContentID()#" );
											expect( event.getResponse() ).toHaveStatus( 404,
													event.getResponse().getMessagesString() );
										} finally {
											variables.entryService.delete( oDraft );
										}
									}
								);
							}
						);

						given(
							"no authentication",
							() => {
								then(
									"creating an entry is still rejected",
									() => {
										var event = this.post(
												"/cbapi/v1/sites/default/entries",
												{ title: "nope", slug: "nope", content: "nope" }
											);
										expect( event.getResponse() ).toHaveStatus( 401,
												event.getResponse().getMessagesString() );
									}
								);
							}
						);
					}
				);

				story(
					"I want to anonymously read published pages",
					() => {
						given(
							"no authentication and a published page",
							() => {
								then(
									"I can list them via index",
									() => {
										var event = this.get( "/cbapi/v1/sites/default/pages" );
										expect( event.getResponse() ).toHaveStatus( 200,
												event.getResponse().getMessagesString() );
										expect( event.getResponse().getData() ).toBeArray().notToBeEmpty();
									}
								);

								then(
									"I can view it via show using its slug",
									() => {
										var event = this.get( "/cbapi/v1/sites/default/pages/products" );
										expect( event.getResponse() ).toHaveStatus( 200,
												event.getResponse().getMessagesString() );
										expect( event.getResponse().getData().slug ).toBe( "products" );
									}
								);
							}
						);

						given(
							"no authentication and a draft (unpublished) page",
							() => {
								then(
									"show returns a 404, never the draft content",
									() => {
										// Not wrapped in withRollback(): the simulated this.get() request
										// runs its own ORM session/transaction and cannot see an uncommitted
										// row, which would make this pass for the wrong reason (invisible,
										// not correctly filtered). Commit for real and clean up after.
										var authorCriteria = { username: variables.testAdminUsername };
										var oAuthor = variables.authorService.findWhere( authorCriteria );
										var oDraft = variables.pageService.new(
												{
													title      : "anon-draft-page",
													slug       : "anon-draft-page",
													isPublished: false,
													site       : variables.siteService.getDefaultSite(),
													creator    : oAuthor
												}
											);
										oDraft.addNewContentVersion(
												content   = "should never be publicly visible",
												changelog = "draft fixture for anonymous API access test",
												author    = oAuthor
											);
										oDraft = variables.pageService.save( oDraft );

										try {
											var event = this.get( "/cbapi/v1/sites/default/pages/#oDraft.getContentID()#" );
											expect( event.getResponse() ).toHaveStatus( 404,
													event.getResponse().getMessagesString() );
										} finally {
											variables.pageService.delete( oDraft );
										}
									}
								);
							}
						);

						given(
							"no authentication",
							() => {
								then(
									"creating a page is still rejected",
									() => {
										var event = this.post(
												"/cbapi/v1/sites/default/pages",
												{ title: "nope", slug: "nope", content: "nope" }
											);
										expect( event.getResponse() ).toHaveStatus( 401,
												event.getResponse().getMessagesString() );
									}
								);
							}
						);
					}
				);

				story(
					"I want to anonymously read published content store items",
					() => {
						given(
							"no authentication and a published content store item",
							() => {
								then(
									"I can list them via index",
									() => {
										var event = this.get( "/cbapi/v1/sites/default/contentstore" );
										expect( event.getResponse() ).toHaveStatus( 200,
												event.getResponse().getMessagesString() );
										expect( event.getResponse().getData() ).toBeArray().notToBeEmpty();
									}
								);

								then(
									"I can view it via show using its slug",
									() => {
										var event = this.get( "/cbapi/v1/sites/default/contentstore/foot" );
										expect( event.getResponse() ).toHaveStatus( 200,
												event.getResponse().getMessagesString() );
										expect( event.getResponse().getData().slug ).toBe( "foot" );
									}
								);
							}
						);

						given(
							"no authentication and a draft (unpublished) content store item",
							() => {
								then(
									"show returns a 404, never the draft content",
									() => {
										// Not wrapped in withRollback(): the simulated this.get() request
										// runs its own ORM session/transaction and cannot see an uncommitted
										// row, which would make this pass for the wrong reason (invisible,
										// not correctly filtered). Commit for real and clean up after.
										var authorCriteria = { username: variables.testAdminUsername };
										var oAuthor = variables.authorService.findWhere( authorCriteria );
										var oDraft = variables.contentStoreService.new(
												{
													title      : "anon-draft-contentstore",
													slug       : "anon-draft-contentstore",
													isPublished: false,
													site       : variables.siteService.getDefaultSite(),
													creator    : oAuthor
												}
											);
										oDraft.addNewContentVersion(
												content   = "should never be publicly visible",
												changelog = "draft fixture for anonymous API access test",
												author    = oAuthor
											);
										oDraft = variables.contentStoreService.save( oDraft );

										try {
											var event = this.get(
													"/cbapi/v1/sites/default/contentstore/#oDraft.getContentID()#"
												);
											expect( event.getResponse() ).toHaveStatus( 404,
													event.getResponse().getMessagesString() );
										} finally {
											variables.contentStoreService.delete( oDraft );
										}
									}
								);
							}
						);

						given(
							"no authentication",
							() => {
								then(
									"creating a content store item is still rejected",
									() => {
										var event = this.post(
												"/cbapi/v1/sites/default/contentstore",
												{ title: "nope", slug: "nope", content: "nope" }
											);
										expect( event.getResponse() ).toHaveStatus( 401,
												event.getResponse().getMessagesString() );
									}
								);
							}
						);
					}
				);

				story(
					"I want author emails kept out of public responses",
					() => {
						beforeEach( () => {
							structDelete( request, "testUserData" );
							var oAuthor = variables.authorService.findWhere( { username : variables.testAdminUsername } );
							variables.oFixture = variables.entryService.new( {
								title         : "public-author-fields",
								slug          : "public-author-fields",
								isPublished   : true,
								publishedDate : dateAdd( "d", -1, now() ),
								site          : variables.siteService.getDefaultSite(),
								creator       : oAuthor
							} );
							variables.oFixture.addNewContentVersion(
								content   = "author field fixture",
								changelog = "fixture",
								author    = oAuthor
							);
							variables.oFixture = variables.entryService.save( variables.oFixture );
							setup();
						} );

						afterEach( () => {
							structDelete( request, "testUserData" );
							variables.entryService.delete( variables.entryService.get( variables.oFixture.getContentID() ) );
						} );

						then( "show returns only the author names", () => {
							var event = this.get( "/cbapi/v1/sites/default/entries/public-author-fields" );
							var data  = event.getResponse().getData();
							expect( structKeyList( data.creator ) ).toBe( "name" );
							expect( structKeyList( data.lastEditor ) ).toBe( "name" );
							expect( structKeyList( data.activeContent.author ) ).toBe( "name" );
							expect( serializeJSON( data ) ).notToInclude( variables.testAdminEmail );
						} );

						then( "index returns only the author names", () => {
							var event = this.get(
								"/cbapi/v1/sites/default/entries",
								{ search : "public-author-fields", includes : "activeContent" }
							);
							var data = event.getResponse().getData();
							expect( data ).toHaveLength( 1 );
							expect( structKeyList( data[ 1 ].creator ) ).toBe( "name" );
							expect( structKeyList( data[ 1 ].activeContent.author ) ).toBe( "name" );
							expect( serializeJSON( data ) ).notToInclude( variables.testAdminEmail );
						} );

						then( "a caller cannot ask for the email through includes", () => {
							var params = {
								includes       : "creator,creatorEmail,activeContent.author,activeContent.authorSnapshot,creatorSnapshot",
								ignoreDefaults : false
							};
							var shown = this.get( "/cbapi/v1/sites/default/entries/public-author-fields", params );
							expect( serializeJSON( shown.getResponse().getData() ) ).notToInclude( variables.testAdminEmail );
							setup();
							params.search = "public-author-fields";
							var listed = this.get( "/cbapi/v1/sites/default/entries", params );
							expect( serializeJSON( listed.getResponse().getData() ) ).notToInclude( variables.testAdminEmail );
						} );

						then( "an editor still gets the full author", () => {
							loginUser();
							setup();
							var event = this.get( "/cbapi/v1/sites/default/entries/public-author-fields" );
							expect( event.getResponse().getData().creator ).toHaveKey( "email" );
						} );
					}
				);

				story(
					"I want administrative resources to remain fully locked down",
					() => {
						given(
							"no authentication",
							() => {
								then(
									"listing sites is still rejected",
									() => {
										var event = this.get( "/cbapi/v1/sites" );
										expect( event.getResponse() ).toHaveStatus( 401,
												event.getResponse().getMessagesString() );
									}
								);

								then(
									"listing menus is still rejected",
									() => {
										var event = this.get( "/cbapi/v1/sites/default/menus" );
										expect( event.getResponse() ).toHaveStatus( 401,
												event.getResponse().getMessagesString() );
									}
								);
							}
						);
					}
				);
			}
		);
	}


	// end run
}