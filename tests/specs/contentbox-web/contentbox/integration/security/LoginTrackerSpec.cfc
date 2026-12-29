/**
 * Failed admin logins must be recorded by username and client IP, so repeated failures block the login
 */
component extends="tests.resources.BaseTest" {
	variables.USERNAME = "login-tracker-spec";

	function run( testResults, testBox ) {
		describe(
			"Login tracker",
			() => {
				beforeEach(
					() => {
						setup();
						trackerService = getInstance( "loginTrackerService@contentbox" );
						settingService = getInstance( "settingService@contentbox" );
						realIP = getInstance( "securityService@contentbox" ).getRealIP();
						tracker = getInstance( "contentbox.models.security.LoginTracker" );
					}
				);

				it(
					"records a failed login by username and by IP",
					() => {
						withRollback(
							() => {
								failLogin( USERNAME );

								expect( attemptsFor( USERNAME ) ).toBe( 1 );
								expect( attemptsFor( realIP ) ).toBe( 1 );
							}
						);
					}
				);

				it(
					"blocks the username and the IP after the maximum of failed logins",
					() => {
						withRollback(
							() => {
								var max = settingService.getSetting( "cb_security_max_attempts" );

								for ( var i = 1; i < max; i++ ) {
									failLogin( USERNAME );
								}
								expect( isBlocked( USERNAME ) ).toBeFalse();

								failLogin( USERNAME );
								expect( attemptsFor( USERNAME ) ).toBe( max );
								expect( isBlocked( USERNAME ) ).toBeTrue();
								expect( isBlocked( realIP ) ).toBeTrue();
							}
						);
					}
				);

				it(
					"does not block a username because of failed logins with another one",
					() => {
						withRollback(
							() => {
								failLogin( USERNAME );
								failLogin( "#USERNAME#-other" );

								expect( attemptsFor( USERNAME ) ).toBe( 1 );
								expect( attemptsFor( realIP ) ).toBe( 2 );
							}
						);
					}
				);

				it(
					"records a username longer than the column",
					() => {
						withRollback(
							() => {
								var longName = repeatString( "x", 300 );
								failLogin( longName );
								failLogin( longName );

								expect( attemptsFor( left( longName, 255 ) ) ).toBe( 2 );
							}
						);
					}
				);
			}
		);
	}

	/**
	 * Run what the admin login announces for one request with wrong credentials
	 */
	private function failLogin( required string username ) {
		var event = getRequestContext();
		var prc = event.getPrivateCollection();

		event.setValue( "username", arguments.username );
		prc.delete( "oBlockByIP" );
		prc.delete( "oBlockByUsername" );

		tracker.cbadmin_preLogin(
			event,
			{},
			""
		);
		tracker.cbadmin_onBadLogin(
			event,
			{},
			""
		);
		ormFlush();
	}

	private numeric function attemptsFor( required string value ) {
		var found = trackerService.findAllByValue( arguments.value );
		return arrayLen( found ) ? found[ 1 ].getAttempts() : 0;
	}

	private boolean function isBlocked( required string value ) {
		return trackerService.isBlocked( trackerService.findAllByValue( arguments.value )[ 1 ] );
	}

}