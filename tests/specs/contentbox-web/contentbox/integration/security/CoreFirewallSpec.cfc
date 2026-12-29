/**
 * The admin is guarded by rules that live in code, which nothing in the database can get ahead of
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "Core firewall", () => {
			beforeEach( () => {
				setup();
				securityService = getInstance( "securityService@contentbox" );
				authorService   = getInstance( "authorService@contentbox" );
				roleService     = getInstance( "roleService@contentbox" );
				ruleService     = getInstance( "securityRuleService@contentbox" );
				securityService.logout();
			} );

			afterEach( () => {
				ormClearSession();
				securityService.logout();
			} );

			it( "puts the core rules ahead of every other rule", () => {
				var rules = firewallRules();
				expect( rules[ 1 ].securelist ).toBe( "^contentbox-admin:" );
				expect( rules[ 1 ].permissions ).toBe( "CONTENTBOX_ADMIN" );
				expect( rules[ 2 ].securelist ).toBe( "^contentbox-filebrowser:" );
				expect( rules[ 2 ].permissions ).toBe( "MEDIAMANAGER_ADMIN" );
			} );

			it( "sends anonymous users away from the admin and the file browser", () => {
				expect( matchedRule( "contentbox-admin:dashboard.index" ) ).toBe( "^contentbox-admin:" );
				expect( matchedRule( "contentbox-filebrowser:home.index" ) ).toBe( "^contentbox-filebrowser:" );
			} );

			it( "leaves the login page open", () => {
				expect( matchedRule( "contentbox-security:security.login" ) ).toBe( "" );
			} );

			it( "lets an administrator in", () => {
				expect( matchedRule( "contentbox-admin:dashboard.index", "lmajano" ) ).toBe( "" );
			} );

			it( "cannot be opened up by a database rule", () => {
				var rule = ruleService.new( {
					"securelist" : "^contentbox-admin:.*",
					"whitelist"  : "",
					"order"      : -100
				} );
				ruleService.save( rule );
				var role = roleService.new( { "role" : "spec-nobody", "description" : "spec" } );
				roleService.save( role );
				var user = authorService.new();
				user.setFirstName( "No" );
				user.setLastName( "Permissions" );
				user.setUsername( "spec-nobody" );
				user.setEmail( "spec-nobody@example.com" );
				user.setPassword( createUUID() );
				user.setIsActive( true );
				user.setRole( role );
				authorService.createNewAuthor( user );
				securityService.logout();

				try {
					// load the tampered rule into the firewall, the way "Apply Rules" does
					var firewall = getController().getInterceptorService().getInterceptor( "cbsecurity@global" );
					firewall.configure();
					firewall.afterAspectsLoad( getRequestContext(), {}, {}, {}, "" );

					expect( matchedRule( "contentbox-admin:dashboard.index", "spec-nobody" ) ).toBe( "^contentbox-admin:" );
				} finally {
					ormClearSession();
					ruleService.delete( ruleService.findWhere( { "order" : -100 } ) );
					authorService.delete( authorService.findByUsername( "spec-nobody" ) );
					roleService.delete( roleService.findByRole( "spec-nobody" ) );
				}
			} );

			it( "retires the shipped rules, edited or not, and keeps the user's own", () => {
				var shipped = ruleService.new( {
					"securelist"  : "^contentbox-admin:contentStore\.(editor|remove|save)",
					"permissions" : "EDITED_BY_A_USER",
					"order"       : 900
				} );
				var own = ruleService.new( { "securelist" : "^mysite:members", "order" : 901 } );
				ruleService.save( shipped );
				ruleService.save( own );

				try {
					createObject(
						"component",
						"contentbox.migrations.2026_12_29_000000_deactivate_core_security_rules"
					).up( getInstance( "SchemaBuilder@qb" ), getInstance( "QueryBuilder@qb" ) );
					ormClearSession();

					var active = ruleService.getSecurityRules();
					var lists  = [];
					for ( var row in active ) {
						lists.append( row.securelist );
					}
					expect( lists ).toInclude( "^mysite:members" );
					expect( lists ).notToInclude( "^contentbox-admin:contentStore\.(editor|remove|save)" );
					expect( ruleService.getActiveRules().map( ( rule ) => rule.getSecurelist() ) ).toBe( lists );
				} finally {
					ormClearSession();
					for ( var order in [ 900, 901 ] ) {
						ruleService.delete( ruleService.findWhere( { "order" : order } ) );
					}
				}
			} );
		} );
	}

	private array function firewallRules(){
		return getController()
			.getInterceptorService()
			.getInterceptor( "cbsecurity@global" )
			.getProperties().firewall.rules.inline;
	}

	/**
	 * The pattern of the firewall rule that blocked an event, or an empty string when none did
	 */
	private string function matchedRule( required string event, string username = "" ){
		setup();
		if ( len( arguments.username ) ) {
			securityService.login( authorService.retrieveUserByUsername( arguments.username ), true );
		}
		var context = execute( event = arguments.event, renderResults = false );
		var rule    = context.getPrivateValue( "cbSecurity_matchedRule", {} );
		securityService.logout();
		return rule.securelist ?: "";
	}

}
