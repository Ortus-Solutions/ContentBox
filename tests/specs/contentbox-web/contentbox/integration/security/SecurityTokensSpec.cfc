/**
 * Password reset tokens and two factor verification codes
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "Security tokens", () => {
			beforeEach( () => {
				setup();
				securityService = getInstance( "securityService@contentbox" );
				provider        = getInstance( "EmailTwoFactorProvider@contentbox-email-twofactor" );
				authorService   = getInstance( "authorService@contentbox" );
				author          = authorService.retrieveUserByUsername( "lmajano" );
			} );

			it( "creates a different reset token every time and accepts it", () => {
				var first  = securityService.generateResetToken( author );
				var second = securityService.generateResetToken( author );

				expect( first ).toHaveLength( 64 ).notToBe( second );
				expect( securityService.validateResetToken( second ).error ).toBeFalse();
				expect( securityService.validateResetToken( "#second#0" ).error ).toBeTrue();
			} );

			it( "accepts the verification code, in any case", () => {
				var code = provider.generateValidationToken( author );

				expect( provider.verifyChallenge( lCase( code ), author ).error ).toBeFalse();
			} );

			it( "replaces the previous code with a new one", () => {
				var first  = provider.generateValidationToken( author );
				var second = provider.generateValidationToken( author );

				expect( first ).notToBe( second );
				expect( provider.verifyChallenge( first, author ).error ).toBeTrue();
				expect( provider.verifyChallenge( second, author ).error ).toBeFalse();
			} );

			it( "kills the code after five wrong guesses", () => {
				var code = provider.generateValidationToken( author );

				for ( var i = 1; i <= 5; i++ ) {
					expect( provider.verifyChallenge( "WRONG#i#", author ).error ).toBeTrue();
				}

				expect( provider.verifyChallenge( code, author ).error ).toBeTrue();
			} );

			it( "does not accept a code twice", () => {
				var code = provider.generateValidationToken( author );
				provider.finalize( code, author );

				expect( provider.verifyChallenge( code, author ).error ).toBeTrue();
			} );
		} );
	}

}
