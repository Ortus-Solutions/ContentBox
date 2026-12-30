/**
 * Secret settings are never shown or changed, and logins only redirect to this site
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "Secret settings", () => {
			beforeEach( () => {
				setup();
				settingService  = getInstance( "settingService@contentbox" );
				securityService = getInstance( "securityService@contentbox" );
				// Make sure the key exists
				securityService.getEncryptionKey();
			} );

			it( "are masked for display, and empty ones stay empty", () => {
				var redacted = settingService.redactSecrets( {
					"cb_enc_key"            : "abc",
					"cb_salt"               : "def",
					"cb_site_mail_password" : "",
					"cb_site_name"          : "My Site"
				} );

				expect( redacted.cb_enc_key ).toBe( "********" );
				expect( redacted.cb_salt ).toBe( "********" );
				expect( redacted.cb_site_mail_password ).toBeEmpty();
				expect( redacted.cb_site_name ).toBe( "My Site" );
			} );

			it( "are not exported", () => {
				var names = settingService.getAllForExport().map( ( item ) => arguments.item.name );

				for ( var secret in [ "cb_enc_key", "cb_salt", "cb_site_mail_password" ] ) {
					expect( names.findNoCase( secret ) ).toBe( 0, secret );
				}
			} );

			it( "cannot be changed by a bulk save or an import", () => {
				var key = securityService.getEncryptionKey();

				withRollback( () => {
					settingService.bulkSave( { "cb_enc_key" : "hijacked" } );
					settingService.importFromData(
						importData = [ { "name" : "cb_enc_key", "value" : "hijacked" } ],
						override   = true,
						importLog  = createObject( "java", "java.lang.StringBuilder" ).init( "" )
					);
					expect( settingService.findWhere( { name : "cb_enc_key" } ).getValue() ).toBe( key );
				} );
			} );

			it( "keeps the mail password when the mask is saved back", () => {
				withRollback( () => {
					settingService.bulkSave( { "cb_site_mail_password" : "s3cret" } );
					settingService.bulkSave( { "cb_site_mail_password" : "********" } );
					expect( settingService.findWhere( { name : "cb_site_mail_password" } ).getValue() ).toBe( "s3cret" );
				} );
				settingService.flushSettingsCache();
			} );

			it( "are not printed by setting tags in content", () => {
				var builder = createObject( "java", "java.lang.StringBuilder" ).init( "[${cb_enc_key}]" );

				getInstance( "SettingRenderer@contentbox" ).cb_onContentRendering(
					getRequestContext(),
					{ builder : builder, content : {} }
				);

				expect( builder.toString() ).toBe( "[********]" );
			} );
		} );

		describe( "Login redirects", () => {
			beforeEach( () => {
				setup();
				securityService = getInstance( "securityService@contentbox" );
			} );

			it( "allows addresses on this site", () => {
				for ( var target in [ "/cbadmin/pages", "http://#cgi.http_host#/cbadmin" ] ) {
					expect( securityService.isSafeRedirect( target ) ).toBeTrue( target );
				}
			} );

			it( "refuses other sites and disguises of them", () => {
				for ( var target in [
					"",
					"https://evil.example.com/",
					"//evil.example.com",
					"/\evil.example.com",
					"javascript:alert(1)",
					"http://#cgi.http_host#@evil.example.com/"
				] ) {
					expect( securityService.isSafeRedirect( target ) ).toBeFalse( target );
				}
			} );
		} );
	}

}
