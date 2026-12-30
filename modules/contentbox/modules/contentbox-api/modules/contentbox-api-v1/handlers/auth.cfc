/**
 * ContentBox API Authentication handler
 */
component extends="baseHandler" {
	// DI
	property name="securityService" inject="securityService@contentbox";

	property name="loginTrackerService" inject="loginTrackerService@contentbox";

	/**
	 * Login to ContentBox and get your JWT Token
	 *
	 * @tags        Authentication
	 * @requestBody contentbox/apidocs/auth/login/requestBody.json
	 * @responses   contentbox/apidocs/auth/login/responses.json
	 * @security  none
	 */
	function login( event, rc, prc ) {
		param rc.username = "";
		param rc.password = "";
		param rc.includes = "permissions,permissionGroups,role.permissions";
		param rc.excludes = "";
		param rc.ignoreDefaults = false;

		// The login blocker counts API and admin logins together
		var realIP = variables.securityService.getRealIP();
		if ( len( variables.loginTrackerService.getLockout( rc.username, realIP ) ) ) {
			prc.response.setErrorMessage( "Too many failed login attempts, please try again later", 429 );
			return;
		}

		// Let's try to get log them in
		try {
			prc.tokens = jwtAuth().attempt( rc.username, rc.password );
		} catch ( "InvalidCredentials" e ) {
			variables.loginTrackerService.recordFailedLogin( rc.username, realIP );
			rethrow;
		}

		// If we get here, credentials are good to go!
		variables.loginTrackerService.recordSuccessfulLogin( rc.username, realIP );

		// Verify if user needs to reset their password?
		if ( prc.oCurrentAuthor.getIsPasswordReset() ) {
			var errorMessage = "Your user needs to reset their password before using the API Services";
			prc
				.response
				.setErrorMessage( errorMessage, event.STATUS.NOT_ALLOWED )
				.addMessage(
					"Please visit #variables.cb.linkAdminLogin()# in order to reset your password."
				);
			return;
		}

		// NOTE: Do NOT call securityService.login() here. The response only needs the tokens and prc.oCurrentAuthor.
		// Persisting an API login into the HTML session would skip the two-factor challenge the HTML login enforces.

		// Build out the response
		prc
			.response
			.setData(
				{
					"tokens": prc.tokens,
					"author": prc.oCurrentAuthor.getMemento(
							includes       = rc.includes,
							excludes       = rc.excludes,
							ignoreDefaults = rc.ignoreDefaults
						)
				}
			)
			.addMessage(
				"Bearer token created and it expires in #jwtAuth().getSettings().jwt.expiration# minutes"
			)
			.addMessage(
				"Refresh token created and it expires in #jwtAuth().getSettings().jwt.refreshExpiration# minutes"
			);
	}

	/**
	 * Logout from ContentBox, you must pass in your JWT Token else we don't know who you are :)
	 *
	 * @tags      Authentication
	 * @responses contentbox/apidocs/auth/logout/responses.json
	 */
	function logout( event, rc, prc ) {
		jwtAuth().logout();
		prc.response.addMessage( "Bye bye!" );
	}

	/**
	 * Refresh your access token, you must pass in your JWT Refresh token
	 *
	 * @tags      Authentication
	 * @responses contentbox/apidocs/auth/refreshToken/responses.json
	 */
	function refreshToken( event, rc, prc ) {
		try {
			// Do cool refreshments via header/rc discovery
			prc.newTokens = jwtAuth().refreshToken();
			// Send valid response
			event
				.getResponse()
				.setData( prc.newTokens )
				.addMessage(
					"Tokens refreshed! The passed in refresh token has been invalidated"
				);
		} catch (RefreshTokensNotActive e) {
			return event.getResponse().setErrorMessage(
					"Refresh Tokens Not Active",
					404,
					"Disabled"
				);
		} catch (TokenNotFoundException e) {
			return event.getResponse().setErrorMessage(
					"The refresh token was not passed via the header or the rc. Cannot refresh the unrefreshable!",
					400,
					"Missing refresh token"
				);
		}
	}

	/**
	 * If logged in, you will be able to see your user information.
	 *
	 * @tags      Authentication
	 * @responses contentbox/apidocs/echo/whoami/responses.json
	 */
	function whoami( event, rc, prc ) secured {
		param rc.includes = "permissions,permissionGroups,role.permissions";
		param rc.excludes = "";
		param rc.ignoreDefaults = false;

		prc.response.setData(
				jwtAuth().getUser().getMemento(
						includes       = rc.includes,
						excludes       = rc.excludes,
						ignoreDefaults = rc.ignoreDefaults
					)
			);
	}

}