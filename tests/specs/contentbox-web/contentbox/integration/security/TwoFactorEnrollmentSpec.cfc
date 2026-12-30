/**
 * Who may enroll or un-enroll a user from two factor authentication
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "Two factor enrollment requests", () => {
			beforeEach( () => {
				setup();
				securityService = getInstance( "securityService@contentbox" );
				authorService   = getInstance( "authorService@contentbox" );
				securityService.logout();
				getInstance( "cacheStorage@cbStorages" ).delete( "passwordVerifiedAuthorID" );
				target   = authorService.retrieveUserByUsername( "lmajano" );
				original = target.getIs2FactorAuth();
				target.setIs2FactorAuth( true );
				authorService.save( target );
			} );

			afterEach( () => {
				ormClearSession();
		target = authorService.retrieveUserByUsername( "lmajano" );
		target.setIs2FactorAuth( original );
				authorService.save( target );
				securityService.logout();
			} );

			it( "does not let an anonymous visitor un-enroll a user", () => {
				var event = submit( "unenroll" );

				expect( event.getValue( "relocate_event", "" ) ).toInclude( "security.login" );
				expect( isEnrolled() ).toBeTrue();
			} );

			it( "does not let an anonymous visitor start an enrollment", () => {
				var event = submit( "process" );

				expect( event.getValue( "relocate_event", "" ) ).toInclude( "security.login" );
			} );

			it( "lets a user who just passed the password check enroll", () => {
				securityService.setPasswordVerified( target );

				var event = submit( "process" );

				expect( event.getValue( "relocate_event", "" ) ).toInclude( "security.twofactor" );
			} );

			it( "rejects an enrollment without a CSRF token", () => {
				securityService.setPasswordVerified( target );

				var event = submit( "process", "" );

				expect( event.getValue( "relocate_event", "" ) ).toInclude( "security.login" );
			} );

			it( "lets a signed in user un-enroll themselves", () => {
				securityService.login( target, true );

				submit( "unenroll" );

				expect( isEnrolled() ).toBeFalse();
			} );
		} );
	}

	private function submit( required action, string token ){
		setup();
		// Each request must load its own entities
		ormClearSession();
		getInstance( "requestStorage@cbStorages" ).delete( "contentbox_author" );
		return this.post(
			route  = "/cbadmin/security/twofactorEnrollment/#arguments.action#",
			params = {
				authorID   : target.getAuthorID(),
				_csrftoken : arguments.token ?: getInstance( "cbcsrf@cbcsrf" ).generate()
			}
		);
	}

	private boolean function isEnrolled(){
		ormClearSession();
		return authorService.retrieveUserByUsername( "lmajano" ).getIs2FactorAuth();
	}

}
