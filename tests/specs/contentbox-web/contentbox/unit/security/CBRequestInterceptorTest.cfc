/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Unit tests for CBRequest interceptors and CBHelper.prepareUIRequest() under cbsecurity 3.10+
 * where prc.oCurrentAuthor is no longer populated on anonymous/unauthenticated requests.
 */
component extends="tests.resources.BaseTest" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll() {
		super.beforeAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run( testResults, testBox ) {
		describe(
			"CBRequest Interceptors with cbsecurity 3.10+ behavior",
			() => {
				beforeEach(
					( currentSpec ) => {
						setup();
						securityService = getInstance( "securityService@contentbox" );
						securityService.logout();
						authorService = getInstance( "authorService@contentbox" );
					}
				);

				describe(
					"contentbox-admin CBRequest.preProcess()",
					() => {
						beforeEach(
							( currentSpec ) => {
								adminCBRequest = getController()
									.getInterceptorService()
									.getInterceptor( "CBRequest@cbAdmin@contentbox-admin" );
							}
						);

						it(
							"initializes prc.oCurrentAuthor cleanly on unauthenticated login requests when prc.oCurrentAuthor is absent",
							() => {
								var event = getRequestContext();
								var rc    = event.getCollection();
								var prc   = event.getPrivateCollection();

								structDelete( prc, "oCurrentAuthor" );
								event.setValue( "event", "contentbox-security:security.login" );

								adminCBRequest.preProcess(
									event = event,
									data  = {},
									rc    = rc,
									prc   = prc
								);

								expect( structKeyExists( prc, "oCurrentAuthor" ) ).toBeTrue();
								expect( prc.oCurrentAuthor.isLoggedIn() ).toBeFalse();
								expect( prc.sideMenuClass ).toBe( "" );
								expect( event.getValue( "relocate_event", "" ) ).toBe( "" );
							}
						);

						it(
							"initializes prc.oCurrentAuthor cleanly on unauthenticated admin requests when prc.oCurrentAuthor is absent",
							() => {
								var event = getRequestContext();
								var rc    = event.getCollection();
								var prc   = event.getPrivateCollection();

								structDelete( prc, "oCurrentAuthor" );
								event.setValue( "event", "contentbox-admin:dashboard.index" );

								adminCBRequest.preProcess(
									event = event,
									data  = {},
									rc    = rc,
									prc   = prc
								);

								expect( structKeyExists( prc, "oCurrentAuthor" ) ).toBeTrue();
								expect( prc.oCurrentAuthor.isLoggedIn() ).toBeFalse();
								expect( prc.sideMenuClass ).toBe( "" );
								expect( event.getValue( "relocate_event", "" ) ).toBe( "" );
							}
						);

						it(
							"preserves an authenticated prc.oCurrentAuthor and applies user preferences",
							() => {
								var event   = getRequestContext();
								var rc      = event.getCollection();
								var prc     = event.getPrivateCollection();
								var oAuthor = prepareMock( authorService.new() );
								oAuthor
									.$( "isLoggedIn", true )
									.$( "getPreference", "true" )
									.$( "getIsPasswordReset", false );

								prc.oCurrentAuthor = oAuthor;
								event.setValue( "event", "contentbox-admin:dashboard.index" );

								adminCBRequest.preProcess(
									event = event,
									data  = {},
									rc    = rc,
									prc   = prc
								);

								expect(
									createObject( "java", "java.lang.System" ).identityHashCode( prc.oCurrentAuthor )
								).toBe(
									createObject( "java", "java.lang.System" ).identityHashCode( oAuthor )
								);
								expect( prc.oCurrentAuthor.isLoggedIn() ).toBeTrue();
								expect( prc.sideMenuClass ).toBe( "sidebar-mini" );
							}
						);
					}
				);

				describe(
					"contentbox-ui CBRequest.postRender() and CBHelper.prepareUIRequest()",
					() => {
						beforeEach(
							( currentSpec ) => {
								uiCBRequest = getController()
									.getInterceptorService()
									.getInterceptor( "CBRequest@contentbox-ui" );
								cbHelper = getInstance( "CBHelper@contentbox" );
							}
						);

						it(
							"populates prc.oCurrentAuthor with an unauthenticated Author in prepareUIRequest() when absent",
							() => {
								var prc = getRequestContext().getPrivateCollection();
								structDelete( prc, "oCurrentAuthor" );

								cbHelper.prepareUIRequest();

								expect( structKeyExists( prc, "oCurrentAuthor" ) ).toBeTrue();
								expect( prc.oCurrentAuthor.isLoggedIn() ).toBeFalse();
							}
						);

						it(
							"does not overwrite an authenticated prc.oCurrentAuthor in prepareUIRequest()",
							() => {
								var prc     = getRequestContext().getPrivateCollection();
								var oAuthor = prepareMock( authorService.new() );
								oAuthor.$( "isLoggedIn", true );
								prc.oCurrentAuthor = oAuthor;

								cbHelper.prepareUIRequest();

								expect(
									createObject( "java", "java.lang.System" ).identityHashCode( prc.oCurrentAuthor )
								).toBe(
									createObject( "java", "java.lang.System" ).identityHashCode( oAuthor )
								);
								expect( prc.oCurrentAuthor.isLoggedIn() ).toBeTrue();
							}
						);

						it(
							"skips admin bar cleanly in contentbox-ui CBRequest.postRender() when prc.oCurrentAuthor is absent",
							() => {
								var event = getRequestContext();
								var rc    = event.getCollection();
								var prc   = event.getPrivateCollection();

								cbHelper.prepareUIRequest();
								structDelete( prc, "oCurrentAuthor" );

								var buffer = createObject( "java", "java.lang.StringBuilder" ).init();
								uiCBRequest.postRender(
									event  = event,
									data   = {},
									buffer = buffer,
									rc     = rc,
									prc    = prc
								);

								expect( buffer.toString() ).toBe( "" );
							}
						);
					}
				);
			}
		);
	}

}
