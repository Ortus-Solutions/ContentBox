/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Passwords are hashed with the BoxLang BCryptHash() and BCryptVerify() functions of the bx-password-encrypt module.
 * Hashes made by an independent bcrypt implementation (the Python bcrypt package, the same format the ContentBox 6 BCrypt module wrote) must keep working after the upgrade.
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ) {
		describe( "Password hashing", () => {
			beforeEach( ( currentSpec ) => {
				// A cost 12 hash of the word "test" made by the Python bcrypt package, an implementation independent of ours
				variables.legacyHash = "$2a$12$nHF0Q2EM6mc2Xj8TBPvOQuRnCpdVYAE/sEBz5PSYChWhD3LpVFSqW";
			} );

			it( "verifies a cost 12 hash made by ContentBox 6", () => {
				expect( BCryptVerify( "test", variables.legacyHash ) ).toBeTrue();
				expect( BCryptVerify( "wrong", variables.legacyHash ) ).toBeFalse();
			} );

			it( "hashes with cost 12 as ContentBox always did", () => {
				var hash = BCryptHash( "My-Password-1", 12 );
				expect( hash ).toStartWith( "$2a$12$" );
				expect( BCryptVerify( "My-Password-1", hash ) ).toBeTrue();
				expect( BCryptVerify( "other", hash ) ).toBeFalse();
			} );

			it( "salts every hash", () => {
				expect( BCryptHash( "same", 12 ) ).notToBe( BCryptHash( "same", 12 ) );
			} );

			it( "compares a password with a hash through the author service", () => {
				var authorService = getInstance( "AuthorService@contentbox" );
				var hash          = BCryptHash( "Another-Pass-9", 12 );
				expect( authorService.isSameHash( "Another-Pass-9", hash ) ).toBeTrue();
				expect( authorService.isSameHash( "nope", hash ) ).toBeFalse();
			} );
		} );
	}

}
