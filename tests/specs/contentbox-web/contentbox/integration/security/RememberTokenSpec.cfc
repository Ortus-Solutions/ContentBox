/**
 * Remember me and trusted device tokens
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "Remember tokens", () => {
			beforeEach( () => {
				setup();
				tokenService    = getInstance( "rememberTokenService@contentbox" );
				securityService = getInstance( "securityService@contentbox" );
				settingService  = getInstance( "settingService@contentbox" );
				authorService   = getInstance( "authorService@contentbox" );
				cookieStorage   = getInstance( "cookieStorage@cbStorages" );
				author          = authorService.retrieveUserByUsername( "lmajano" );
				tokenService.revokeAllTokens();
			} );

			afterEach( () => {
				securityService.logout();
				tokenService.revokeAllTokens();
			} );

			it( "stores only the hash of a token", () => {
				var result = tokenService.createToken( author, 7 );

				expect( result.token.getToken() ).notToBe( result.rawToken ).toHaveLength( 64 );
				expect( tokenService.validateToken( result.rawToken ).getAuthor().getAuthorID() ).toBe( author.getAuthorID() );
			} );

			it( "rejects unknown, expired, revoked and wrong type tokens", () => {
				var expired = tokenService.createToken( author, 7 );
				expired.token.setExpiration( dateAdd( "d", -1, now() ) );
				tokenService.save( expired.token );
				var revoked = tokenService.createToken( author, 7 );
				var device  = tokenService.createToken( author, 7, "device" );

				expect( tokenService.revokeToken( revoked.rawToken ) ).toBeTrue();

				for ( var rawToken in [ "nope", expired.rawToken, revoked.rawToken, device.rawToken ] ) {
					expect( () => tokenService.validateToken( rawToken ) ).toThrow( type = "RememberToken.Invalid" );
				}
			} );

			it( "restores a remembered author and rotates the token", () => {
				securityService.rememberUser( author );
				var first = cookieStorage.get( "contentbox_remember_token", "" );

				var restored = securityService.restoreRememberedAuthor();

				expect( restored.getAuthorID() ).toBe( author.getAuthorID() );
				expect( cookieStorage.get( "contentbox_remember_token", "" ) ).notToBe( first );
				expect( () => tokenService.validateToken( first ) ).toThrow( type = "RememberToken.Invalid" );
			} );

			it( "does not restore when the administrator turns the feature off", () => {
				securityService.rememberUser( author );
				var setting = settingService.findWhere( { name : "cb_security_rememberme_allow" } );
				setting.setValue( "false" );
				settingService.save( setting );
				settingService.flushSettingsCache();

				try {
					expect( securityService.restoreRememberedAuthor() ).toBeNull();
				} finally {
					setting.setValue( "true" );
					settingService.save( setting );
					settingService.flushSettingsCache();
				}
			} );

			it( "revokes the current token on logout", () => {
				securityService.rememberUser( author );
				var rawToken = cookieStorage.get( "contentbox_remember_token", "" );

				securityService.logout();

				expect( () => tokenService.validateToken( rawToken ) ).toThrow( type = "RememberToken.Invalid" );
			} );

			it( "revokes every token of an author when the password changes", () => {
				var result   = tokenService.createToken( author, 7 );
				var original = author.getPassword();

				try {
					author.setPassword( "a-brand-new-password" );
					authorService.save( author = author, passwordChange = true );

					expect( () => tokenService.validateToken( result.rawToken ) ).toThrow( type = "RememberToken.Invalid" );
				} finally {
					author.setPassword( original );
					authorService.save( author );
				}
			} );

			it( "purges only expired tokens", () => {
				var expired = tokenService.createToken( author, 7 );
				expired.token.setExpiration( dateAdd( "d", -1, now() ) );
				tokenService.save( expired.token );
				var active = tokenService.createToken( author, 7 );

				expect( tokenService.purgeExpiredTokens() ).toBe( 1 );
				expect( tokenService.validateToken( active.rawToken ) ).toBeComponent();
			} );
		} );
	}

}
