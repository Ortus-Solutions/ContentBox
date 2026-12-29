/**
 * Enroll Authors in two factor authentication methods
 */
component extends="baseHandler" {

	// Only accept state changes over POST
	this.allowedMethods = { "process" : "POST", "unenroll" : "POST" };

	/**
	 * Executes before all handler actions
	 */
	any function preHandler(
		event,
		rc,
		prc,
		action,
		eventArguments
	) {
		super.preHandler( argumentCollection = arguments );

		// Param In Arguments
		event
			.paramValue( "authorID", 0 )
			.paramValue( "relocationURL", "" )
			.paramValue( "rememberMe", false );

		// Detect In arguments from eventarguments incorporation
		var inArgs = [ "authorID", "relocationURL", "rememberMe"];
		for ( var thisArg in inArgs ) {
			if ( eventArguments.keyExists( thisArg ) ) {
				rc[ thisArg ] = eventArguments[ thisArg ];
			}
		}

		// Get Author to enroll
		prc.oAuthor = variables.authorService.get( id = rc.authorID );

		// Validate Author
		if ( !prc.oAuthor.isLoaded() ) {
			messagebox.warn( cb.r( "twofactor.invalidAuthor@security" ) );
			relocate( "#prc.cbAdminEntryPoint#/security/login" );
			return;
		}
	}

	/**
	 * Force Enrollment Form
	 */
	function forceEnrollment( event, rc, prc ) {
		if ( !canEnroll( prc ) ) {
			return denyAccess( prc );
		}

		// If not relocation URL set, default to editor
		if ( !rc.relocationURL.len() ) {
			rc.relocationURL = event.buildLink(
					"#prc.cbAdminEntryPoint#/authors/editor/authorID/#prc.oCurrentAuthor.getAuthorID()###twofactor"
				);
		}
		prc.xehEnroll = "#prc.cbAdminEntryPoint#.security.twofactorEnrollment.process";
		prc.twoFactorProvider = twoFactorService.getDefaultProviderObject();
		event.setView( "twofactor/forceEnrollment" );
	}

	/**
	 * Process an enrollment for a user.
	 */
	any function process( event, rc, prc ) {
		if ( !canEnroll( prc ) ) {
			return denyAccess( prc );
		}
		if ( !csrfVerify( event.getValue( "_csrftoken", "" ) ) ) {
			return denyAccess( prc, "messages.invalid_token@security" );
		}

		// Save Provider Preferences
		var allPreferences = {};
		for ( var key in rc ) {
			if ( reFindNoCase( "^preference\.", key ) ) {
				allPreferences[ listLast( key, "." ) ] = rc[ key ];
			}
		}
		prc.oAuthor.setPreferences( allPreferences );
		variables.authorService.save( prc.oAuthor );

		// Flash data needed for two factor checks
		flash.put(
				"authorData",
				{
					authorID    : prc.oAuthor.getAuthorID(),
					rememberMe  : rc.rememberMe,
					securedURL  : rc.relocationURL,
					isEnrollment: true
				}
			);

		// Send challenge
		var twoFactorResults = twoFactorService.sendChallenge( prc.oAuthor );
		// Verify error, if so, log it and setup a messagebox
		if ( twoFactorResults.error ) {
			log.error( twoFactorResults.messages );
			messagebox.error( cb.r( "twofactor.error@security" ) );
		}

		// Relocate to two factor auth presenter
		relocate( event = "#prc.cbAdminEntryPoint#.security.twofactor" );
	}

	/**
	 * Un-enroll an author from two factor authentication
	 */
	function unenroll( event, rc, prc ) {
		var isSelf = prc.oCurrentAuthor.isLoggedIn() && prc.oCurrentAuthor.getAuthorID() == prc.oAuthor.getAuthorID();
		var isUserAdmin = prc.oCurrentAuthor.isLoggedIn() && prc.oCurrentAuthor.hasPermission( "AUTHOR_ADMIN" );
		if ( !isSelf && !isUserAdmin ) {
			return denyAccess( prc );
		}
		if ( !csrfVerify( event.getValue( "_csrftoken", "" ) ) ) {
			return denyAccess( prc, "messages.invalid_token@security" );
		}

		prc.oAuthor.setIs2FactorAuth( false );
		variables.authorService.save( prc.oAuthor );
		messagebox.info( cb.r( "twofactor.unenrollment@security" ) );
		relocate(
			"#prc.cbAdminEntryPoint#/authors/editor/authorID/#prc.oAuthor.getAuthorID()###twofactor"
		);
	}

	/*********************************** PRIVATE ***********************************/

	/**
	 * Only the signed in user, or a user who just passed the password check at login, may enroll
	 */
	private boolean function canEnroll( required prc ) {
		if ( arguments.prc.oCurrentAuthor.isLoggedIn() ) {
			return arguments.prc.oCurrentAuthor.getAuthorID() == arguments.prc.oAuthor.getAuthorID();
		}
		return variables.securityService.isPasswordVerified( arguments.prc.oAuthor );
	}

	/**
	 * Send away a request which is not allowed
	 */
	private function denyAccess( required prc, string message = "twofactor.illegalAuthorEnrollment@security" ) {
		variables.messagebox.warn( variables.cb.r( arguments.message ) );
		relocate(
			arguments.prc.oCurrentAuthor.isLoggedIn()
			 ? "#arguments.prc.cbAdminEntryPoint#.dashboard"
			 : "#arguments.prc.cbAdminEntryPoint#.security.login"
		);
	}

}