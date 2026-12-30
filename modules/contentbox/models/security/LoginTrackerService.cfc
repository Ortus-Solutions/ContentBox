/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * This Service tracks logins into the ContentBox System
 */
component extends="cborm.models.VirtualEntityService" singleton {
	// DI
	property name="settingService" inject="id:settingService@contentbox";

	property name="cb" inject="cbhelper@contentbox";

	property name="log" inject="logbox:logger:{this}";

	/**
	 * Constructor
	 */
	function init() {
		// init it
		super.init( entityName = "cbLoginAttempt" );
		return this;
	}

	/**
	 * Verify if an attempt is being blocked or not
	 *
	 * @attempt The login attempt object
	 *
	 * @return If the attempt was blocked or not
	 */
	boolean function isBlocked( LoginAttempt attempt ) {
		var max_attempts = variables.settingService.getSetting( "cb_security_max_attempts" );
		var max_blockTime = variables.settingService.getSetting( "cb_security_blocktime" );

		if (
			arguments.attempt.getAttempts() GTE max_attempts &&
				(
					dateDiff(
							"n",
							arguments.attempt.getCreatedDate(),
							now()
						) LTE
						max_blockTime
				)
		) {
			return true;
		}

		return false;
	}

	/**
	 * Verify if a login must be refused because of too many failed attempts. Shared by the admin and the API.
	 *
	 * @username The username trying to log in
	 * @ip       The client IP address
	 *
	 * @return What is locked out: "ip", "username", or an empty string if the login may proceed
	 */
	string function getLockout( required string username, required string ip ) {
		if ( !variables.settingService.getSetting( "cb_security_login_blocker" ) ) {
			return "";
		}
		// Forget the attempts whose block time has passed
		reset();

		if ( isBlocked( findOrNew( arguments.ip ) ) ) {
			return "ip";
		}
		return isBlocked( findOrNew( arguments.username ) ) ? "username" : "";
	}

	/**
	 * Count a failed login against the username and the client IP
	 *
	 * @username The username that failed to log in
	 * @ip       The client IP address
	 */
	LoginTrackerService function recordFailedLogin( required string username, required string ip ) {
		if ( !variables.settingService.getSetting( "cb_security_login_blocker" ) ) {
			return this;
		}

		for ( var value in [ arguments.ip, arguments.username ] ) {
			var oAttempt = findOrNew( value );
			oAttempt.setAttempts( oAttempt.getAttempts() + 1 );
			oAttempt.setCreatedDate( now() );
			save( oAttempt );
		}

		return this;
	}

	/**
	 * Clear the failed attempts after a successful login and remember where it came from
	 *
	 * @username The username that logged in
	 * @ip       The client IP address
	 */
	LoginTrackerService function recordSuccessfulLogin( required string username, required string ip ) {
		if ( !variables.settingService.getSetting( "cb_security_login_blocker" ) ) {
			return this;
		}

		// Keep one success record per username, so the IP record is removed
		var aIPAttempts = findAllByValue( arguments.ip );
		if ( arrayLen( aIPAttempts ) ) {
			delete( aIPAttempts[ 1 ] );
		}

		var oAttempt = findOrNew( arguments.username );
		oAttempt.setLastLoginSuccessIP( arguments.ip );
		oAttempt.setCreatedDate( now() );
		oAttempt.setAttempts( 0 );
		save( oAttempt );

		return this;
	}

	/**
	 * Retrieve all auth logs
	 *
	 * @sortOrder The sorting columns.
	 */
	public array function getAll( sortOrder = "attempts" ) {
		var allEntries = list( sortOrder = arguments.sortOrder );

		for ( var e in allEntries ) {
			if ( isBlocked( e ) ) {
				e.setIsBlocked( true );
			}
		}

		return allEntries;
	}

	/**
	 * Get the last successful logins
	 *
	 * @max How many to retrieve
	 */
	function getLastLogins( required numeric max ) {
		return newCriteria().isNotNull( "lastLoginSuccessIP" ).list(
				asQuery   = false,
				max       = arguments.max,
				sortOrder = "createdDate DESC"
			);
	}

	/**
	 * Truncate the entire auth logs
	 */
	LoginTrackerService function truncate() {
		queryExecute( "TRUNCATE TABLE cb_loginAttempts" );
		return this;
	}

	/**
	 * Rotate auth logs
	 * Usually called by the {@code LoginTracker} Interceptor asynchronously
	 */
	LoginTrackerService function rotate() {
		// if disabled, we do not track logins
		if ( !settingService.getSetting( "cb_security_login_blocker" ) ) {
			log.debug(
					"Rotation not enabled since the security login blocker is disabled"
				);
			return this;
		}

		var maxLogs   = variables.settingService.getSetting( "cb_security_max_auth_logs" );
		var totalLogs = count();

		// only if we have a max logs and we have gone above max logs, let's truncate
		if ( len( maxLogs ) && isNumeric( maxLogs ) && totalLogs > maxLogs ) {
			var aToDelete = newCriteria().withProjections( property = "loginAttemptsID" ).list(
					max       = ( totalLogs - maxLogs ),
					sortOrder = "createdDate ASC"
				);

			var hql = "
			DELETE FROM cbLoginAttempt
			WHERE id IN :idsToDelete
			";

			// The query must be chunked to avoid "Too many parameters were provided in this RPC request" since some DBMS' have limits on the number of parameters in a single query
			var results   = 0;
			var chunkSize = 1000;

			for ( var offset = 1; offset <= arrayLen( aToDelete ); offset += chunkSize ) {
				results += executeQuery(
					query  : hql,
					params : { "idsToDelete" : arraySlice( aToDelete, offset, chunkSize ) },
					asQuery: false
				);
			}

			// log it
			log.info( "Rotated auth logs", results );
		} else {
			log.debug( "No auth logs to rotate" );
		}

		return this;
	}

	/**
	 * Reset login attempts if the time limit is reached
	 */
	LoginTrackerService function reset() {
		var limit = dateAdd(
			"n",
			variables.settingService.getSetting( "cb_security_blocktime" ) * -1,
			now()
		);

		// reset entries
		var hql = "
		UPDATE cbLoginAttempt
		SET 	attempts = 0
		WHERE 	createdDate <= :limit
		";

		var params = { "limit": limit };

		// run it
		executeQuery(
			query   = hql,
			params  = params,
			asQuery = false
		);

		return this;
	}

	/**
	 * Get the tracking record of a username or IP address, or a new one
	 *
	 * @value The username or IP address
	 */
	private LoginAttempt function findOrNew( required string value ) {
		// same length as the value column
		var trackedValue = left( arguments.value, 255 );
		var aAttempts    = findAllByValue( trackedValue );

		return arrayLen( aAttempts ) ? aAttempts[ 1 ] : new ( { value : trackedValue } );
	}

}