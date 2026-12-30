/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Listens to login attempts to keep track of them via the Login Tracker System
 */
component extends="coldbox.system.Interceptor" {
	// DI
	property name="settingService" inject="id:settingService@contentbox";

	property name="securityService" inject="id:securityService@contentbox";

	property name="loginTrackerService" inject="id:loginTrackerService@contentbox";

	property name="cb" inject="cbhelper@contentbox";

	property name="systemUtil" inject="SystemUtil@contentbox";

	property name="messagebox" inject="messagebox@cbMessagebox";

	/**
	 * Configure interceptor
	 */
	function configure() {
		return this;
	}

	/**
	 * Before login check if user has been blocked. It will verify login attempts
	 * by username and IP address and block accordingly.
	 */
	function cbadmin_preLogin( event, data, buffer ) {
		var realIP       = variables.securityService.getRealIP();
		var realUsername = event.getValue( "username", "" );
		var lockout      = loginTrackerService.getLockout( realUsername, realIP );

		// If blocked, relocate
		if ( len( lockout ) ) {
			messagebox.warn( cb.r( "messages.#lockout#_blocked@security" ) );
			// Log it
			log.warn(
					"Request blocked (#realIP#;#realUsername#) via login tracker"
				);
			// Relocate
			relocate( "#event.getPrivateValue( "cbAdminEntryPoint" )#.security.login" );
		}
	}

	/**
	 * Listen to successful logins
	 */
	function cbadmin_onLogin( event, data, buffer ) {
		loginTrackerService.recordSuccessfulLogin(
				securityService.getAuthorSession().getUsername(),
				variables.securityService.getRealIP()
			);
	}

	/**
	 * If logins fails, count it against the username and IP, so we can verify later if they will be blocked
	 */
	void function cbadmin_onBadLogin( event, data, buffer ) {
		loginTrackerService.recordFailedLogin(
				event.getValue( "username", "" ),
				variables.securityService.getRealIP()
			);
	}

}
