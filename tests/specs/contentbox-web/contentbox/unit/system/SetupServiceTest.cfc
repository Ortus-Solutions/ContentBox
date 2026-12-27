/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Unit tests for the SetupService that replaced the web installer. All collaborators are mocked, nothing is written to the database.
 */
component extends="tests.resources.BaseTest" {

	/*********************************** BDD SUITES ***********************************/

	function run( testResults, testBox ) {
		describe( "Setup Service", () => {
			beforeEach( ( currentSpec ) => {
				variables.options = {
					adminUsername : "alice",
					adminEmail    : "alice@example.com",
					adminPassword : "Str0ng-Pass-123",
					siteName      : "Alice Site",
					siteDomain    : "alice.example.com"
				};

				variables.site = createStub().$( "getSlug", "default" );
				variables.author = createStub().$( "getUsername", "alice" );
				variables.author.$( "setIsActive", variables.author );
				variables.author.$( "setRole", variables.author );

				variables.settingService = createMock( "contentbox.models.system.SettingService" )
					.$( "isCBReady", false )
					.$( "activateCB" )
					.$( "flushSettingsCache" )
					.$( "saveAll" )
					.$( "findByName", createStub().$( "setValue", createStub() ) );
				variables.authorService = createStub()
					.$( "new", variables.author )
					.$( "save", variables.author );
				variables.siteService = createStub()
					.$( "new", variables.site )
					.$( "save", variables.site );
				variables.roleService = createStub().$( "findByRole", createStub() );
				variables.securityRuleService = createStub().$( "resetRules" );
				variables.firewall = createStub().$( "configure" );
				variables.interceptorService = createStub().$( "getInterceptor", variables.firewall );
				variables.coldbox = createStub().$( "getInterceptorService", variables.interceptorService );

				variables.model = createMock( "contentbox.models.system.SetupService" )
					.init()
					.$property( "settingService", "variables", variables.settingService )
					.$property( "authorService", "variables", variables.authorService )
					.$property( "siteService", "variables", variables.siteService )
					.$property( "roleService", "variables", variables.roleService )
					.$property( "securityRuleService", "variables", variables.securityRuleService )
					.$property( "coldbox", "variables", variables.coldbox )
					.$property( "log", "variables", createLogStub() );
			} );

			it( "does nothing when ContentBox is already set up", () => {
				variables.settingService.$( "isCBReady", true );

				var results = variables.model.setup( variables.options );

				expect( results.alreadySetup ).toBeTrue();
				expect( variables.authorService.$count( "save" ) ).toBe( 0 );
				expect( variables.siteService.$count( "save" ) ).toBe( 0 );
				expect( variables.settingService.$count( "activateCB" ) ).toBe( 0 );
			} );

			it( "requires an admin username, email and password", () => {
				expect( () => variables.model.setup( {} ) ).toThrow( type = "SetupService.InvalidOptions" );

				try {
					variables.model.setup( {} );
				} catch ( any e ) {
					expect( e.message ).toInclude( "adminUsername" );
					expect( e.message ).toInclude( "CONTENTBOX_ADMIN_EMAIL" );
					expect( e.message ).toInclude( "adminPassword" );
				}
				expect( variables.authorService.$count( "save" ) ).toBe( 0 );
			} );

			it( "rejects a weak admin password before it writes anything", () => {
				[ "short1A!", "alllowercase1!", "ALLUPPERCASE1!", "NoDigitsHere!", "NoSymbols123x" ].each( ( weak ) => {
					variables.options.adminPassword = weak;
					expect( () => variables.model.setup( variables.options ) ).toThrow(
						type  = "SetupService.InvalidOptions",
						regex = "adminPassword"
					);
				} );
				expect( variables.authorService.$count( "save" ) ).toBe( 0 );
			} );

			it( "keeps the admin password exactly as given, spaces included", () => {
				variables.options.adminPassword = " Str0ng-Pass-123 ";
				variables.model.setup( variables.options );
				expect( variables.authorService.$callLog().new[ 1 ][ 1 ].password ).toBe( " Str0ng-Pass-123 " );
			} );

			it( "flushes the settings cache once everything is saved", () => {
				variables.model.setup( variables.options );
				expect( variables.settingService.$count( "flushSettingsCache" ) ).toBe( 1 );
			} );

			it( "rejects an invalid admin email", () => {
				variables.options.adminEmail = "not-an-email";
				expect( () => variables.model.setup( variables.options ) ).toThrow( type = "SetupService.InvalidOptions" );
				expect( variables.authorService.$count( "save" ) ).toBe( 0 );
			} );

			it( "creates the admin, the default site, the settings and the security rules, then activates ContentBox", () => {
				var results = variables.model.setup( variables.options );

				expect( results.alreadySetup ).toBeFalse();
				expect( results.adminUsername ).toBe( "alice" );
				expect( results.siteSlug ).toBe( "default" );

				// the admin carries the typed values and is an administrator
				var authorProps = variables.authorService.$callLog().new[ 1 ][ 1 ];
				expect( authorProps.username ).toBe( "alice" );
				expect( authorProps.email ).toBe( "alice@example.com" );
				expect( authorProps.password ).toBe( "Str0ng-Pass-123" );
				expect( variables.roleService.$callLog().findByRole[ 1 ][ 1 ] ).toBe( "Administrator" );

				// the default site gets the domain, the escaped domain regex and the admin email as notification email
				var siteArgs = variables.siteService.$callLog().new[ 1 ][ 1 ];
				expect( siteArgs.slug ).toBe( "default" );
				expect( siteArgs.name ).toBe( "Alice Site" );
				expect( siteArgs.domain ).toBe( "alice.example.com" );
				expect( siteArgs.domainRegex ).toBe( "alice\.example\.com" );
				expect( siteArgs.notificationEmails ).toBe( "alice@example.com" );

				expect( variables.securityRuleService.$count( "resetRules" ) ).toBe( 1 );
				expect( variables.settingService.$count( "saveAll" ) ).toBe( 1 );
				expect( variables.firewall.$count( "configure" ) ).toBe( 1 );
			} );

			it( "marks ContentBox active only after everything else was saved", () => {
				var order = [];
				var theAuthor = variables.author;
				var theSite   = variables.site;
				variables.authorService.$( "save" ).$callback( () => {
					order.append( "author" );
					return theAuthor;
				} );
				variables.siteService.$( "save" ).$callback( () => {
					order.append( "site" );
					return theSite;
				} );
				variables.securityRuleService.$( "resetRules" ).$callback( () => {
					order.append( "rules" );
				} );
				variables.settingService.$( "activateCB" ).$callback( () => {
					order.append( "activate" );
				} );

				variables.model.setup( variables.options );

				expect( order ).toBe( [ "author", "site", "rules", "activate" ] );
			} );

			it( "keeps going when the security firewall is not loaded yet", () => {
				variables.firewall.$( "configure" ).$throws( message = "not loaded" );
				var results = variables.model.setup( variables.options );
				expect( results.alreadySetup ).toBeFalse();
			} );

			describe( "environment variables", () => {
				it( "has nothing to do when the required variables are missing", () => {
					variables.model.$( "readSetting", "" );
					expect( variables.model.hasEnvironmentOptions() ).toBeFalse();
					expect( variables.model.getOptionsFromEnvironment() ).toBeEmpty();
				} );

				it( "reads the options from the CONTENTBOX_ environment variables", () => {
					var env = {
						"CONTENTBOX_ADMIN_USERNAME" : "bob",
						"CONTENTBOX_ADMIN_EMAIL"    : "bob@example.com",
						"CONTENTBOX_ADMIN_PASSWORD" : " Bob-Pass-123 ",
						"CONTENTBOX_SITE_NAME"      : "  Bob Site  "
					};
					variables.model.$( "readSetting" ).$callback( ( name ) => env.keyExists( name ) ? env[ name ] : "" );

					expect( variables.model.hasEnvironmentOptions() ).toBeTrue();
					var found = variables.model.getOptionsFromEnvironment();
					expect( found ).toHaveKey( "adminUsername" );
					expect( found.adminUsername ).toBe( "bob" );
					expect( found.siteName ).toBe( "Bob Site" );
					// the password is not trimmed, the other options are
					expect( found.adminPassword ).toBe( " Bob-Pass-123 " );
					// options that are not set are left out so the defaults apply
					expect( found ).notToHaveKey( "siteTagLine" );
				} );
			} );
		} );
	}

	/**
	 * A log object that accepts any call
	 */
	private function createLogStub(){
		return createStub().$( "info" ).$( "warn" ).$( "error" ).$( "debug" );
	}

}
