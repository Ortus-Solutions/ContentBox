/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Integration tests verifying ContentBox admin, security, and UI routes work properly with
 * cbsecurity 3.10+ where prc.oCurrentAuthor is no longer populated on anonymous requests.
 */
component extends="tests.resources.BaseTest" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll() {
		super.beforeAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run( testResults, testBox ) {
		describe(
			"Anonymous and Authenticated Request Security (cbsecurity 3.10+)",
			() => {
				beforeEach(
					( currentSpec ) => {
						setup();
						securityService = getInstance( "securityService@contentbox" );
						authorService   = getInstance( "authorService@contentbox" );
						securityService.logout();
						// Explicitly mirror cbsecurity 3.10+: prc.oCurrentAuthor is absent before request execution
						structDelete( getRequestContext().getPrivateCollection(), "oCurrentAuthor" );
					}
				);

				afterEach(
					( currentSpec ) => {
						securityService.logout();
					}
				);

				it(
					"redirects unauthenticated /cbadmin requests to login without KeyNotFoundException",
					() => {
						var event = execute( route = "/cbadmin" );
						expect( event.getValue( "relocate_event", "" ) ).toInclude( "cbadmin/security/login" );
					}
				);

				it(
					"renders whitelisted security login and lostPassword routes when prc.oCurrentAuthor is not pre-populated",
					() => {
						var loginEvent = execute( route = "/cbadmin/security/login" );
						var loginPrc   = loginEvent.getPrivateCollection();
						expect( structKeyExists( loginPrc, "oCurrentAuthor" ) ).toBeTrue();
						expect( loginPrc.oCurrentAuthor.isLoggedIn() ).toBeFalse();
						expect( loginEvent.getCurrentView() ).toBe( "security/login" );

						setup();
						structDelete( getRequestContext().getPrivateCollection(), "oCurrentAuthor" );
						var lostEvent = execute( event = "contentbox-security:security.lostPassword" );
						var lostPrc   = lostEvent.getPrivateCollection();
						expect( structKeyExists( lostPrc, "oCurrentAuthor" ) ).toBeTrue();
						expect( lostPrc.oCurrentAuthor.isLoggedIn() ).toBeFalse();
						expect( lostEvent.getCurrentView() ).toBe( "security/lostPassword" );
					}
				);

				it(
					"handles whitelisted two-factor and enrollment routes without prc.oCurrentAuthor pre-populated",
					() => {
						var oAuthor = authorService.findByUsername( "lmajano" );
						expect( isNull( oAuthor ) ).toBeFalse();

						var enrollmentEvent = execute(
							event          = "contentbox-security:twofactorEnrollment.forceEnrollment",
							eventArguments = {
								authorID      : oAuthor.getAuthorID(),
								relocationURL : "",
								rememberMe    : false
							}
						);
						var enrollmentPrc = enrollmentEvent.getPrivateCollection();
						expect( structKeyExists( enrollmentPrc, "oCurrentAuthor" ) ).toBeTrue();
						expect( enrollmentPrc.oCurrentAuthor.isLoggedIn() ).toBeFalse();
						expect( enrollmentEvent.getCurrentView() ).toBe( "twofactor/forceEnrollment" );

						// Verify twofactor.doValidation logs the user in when prc.oCurrentAuthor was not pre-populated
						setup();
						structDelete( getRequestContext().getPrivateCollection(), "oCurrentAuthor" );
						var twoFactorService = getInstance( "twoFactorService@contentbox" );
						var token            = twoFactorService.getDefaultProviderObject().generateValidationToken( oAuthor );
						getFlashScope()
							.put(
								"authorData",
								{
									authorID     : oAuthor.getAuthorID(),
									rememberMe   : 0,
									securedURL   : "",
									isEnrollment : false
								}
							);
						var validateEvent = this.post(
							route         = "/cbadmin/security/twofactor/doValidation",
							params        = { twofactorCode : token },
							renderResults = false
						);
						expect( securityService.isLoggedIn() ).toBeTrue();
						expect( validateEvent.getValue( "relocate_event", "" ) ).toInclude( "dashboard" );
					}
				);

				it(
					"renders public contentbox-ui routes cleanly when anonymous",
					() => {
						var uiEvent = execute( route = "/" );
						var uiPrc   = uiEvent.getPrivateCollection();
						expect( structKeyExists( uiPrc, "oCurrentAuthor" ) ).toBeTrue();
						expect( uiPrc.oCurrentAuthor.isLoggedIn() ).toBeFalse();

						setup();
						structDelete( getRequestContext().getPrivateCollection(), "oCurrentAuthor" );
						var blogEntryEvent = execute(
							event          = "contentbox-ui:blog.entry",
							eventArguments = { entrySlug : "non-existent-entry-slug" }
						);
						expect( blogEntryEvent.getPrivateValue( "oCurrentAuthor" ).isLoggedIn() ).toBeFalse();

						setup();
						structDelete( getRequestContext().getPrivateCollection(), "oCurrentAuthor" );
						var pageEvent = execute( route = "/about" );
						expect( pageEvent.getPrivateValue( "oCurrentAuthor" ).isLoggedIn() ).toBeFalse();

						setup();
						structDelete( getRequestContext().getPrivateCollection(), "oCurrentAuthor" );
						var previewEvent = execute( event = "contentbox-ui:content.previewSite" );
						expect( previewEvent.getValue( "relocate_URL", previewEvent.getValue( "relocate_event", "" ) ) ).notToBeEmpty();
					}
				);

				it(
					"populates prc.oCurrentAuthor with the logged-in Author on authenticated admin requests",
					() => {
						var oAuthor = authorService.findByUsername( "lmajano" );
						expect( isNull( oAuthor ) ).toBeFalse();

						securityService.login( oAuthor, true );

						var event = execute( route = "/cbadmin" );
						var prc   = event.getPrivateCollection();

						expect( structKeyExists( prc, "oCurrentAuthor" ) ).toBeTrue();
						expect( prc.oCurrentAuthor.isLoggedIn() ).toBeTrue();
						expect( prc.oCurrentAuthor.getAuthorID() ).toBe( oAuthor.getAuthorID() );
						expect( event.getValue( "relocate_event", "" ) ).toBe( "" );
					}
				);
			}
		);
	}

}
