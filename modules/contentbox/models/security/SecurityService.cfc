/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Our contentbox security service must match our interface: ISecurityService
 */
component singleton {
	// Dependencies
	property name="authorService" inject="authorService@contentbox";

	property name="settingService" inject="settingService@contentbox";

	property name="siteService" inject="siteService@contentbox";

	property name="cacheStorage" inject="cacheStorage@cbStorages";

	property name="cookieStorage" inject="cookieStorage@cbStorages";

	property name="requestStorage" inject="RequestStorage@cbstorages";

	property name="rememberTokenService" inject="rememberTokenService@contentbox";

	property name="mailService" inject="mailService@cbmailservices";

	property name="renderer" inject="coldbox:renderer";

	property name="CBHelper" inject="CBHelper@contentbox";

	property name="log" inject="logbox:logger:{this}";

	property name="cache" inject="cachebox:template";


	property name="cbCSRF" inject="@cbcsrf";

	// Properties
	property name="encryptionKey";
	// Static key to identify an author in a request: more for api interaction than web.
	variables.AUTHOR_KEY = "contentbox_author";
	// Cookie that remembers a browser
	variables.REMEMBER_COOKIE = "contentbox_remember_token";

	/**
	 * Constructor
	 */
	SecurityService function init() {
		variables.encryptionKey = "";
		return this;
	}

	/**
	 * Update an author's last login timestamp
	 *
	 * @author The author object
	 */
	Author function updateAuthorLoginTimestamp( required author ) {
		arguments.author.setLastLogin( now() );
		variables.authorService.save( arguments.author );
		return arguments.author;
	}

	/**
	 * Alias to getAuthorSession() created to satisfy JWT Services
	 */
	function getUser() {
		return this.getAuthorSession();
	}

	/**
	 * Tries to get the currently logged in user by using our lookup algorithm:
	 *
	 * - Look in request storage
	 * - Look in cache
	 * - Look in remember me cookie
	 * - Tough look, you are an invalid user, return an unauthenticated user
	 *
	 * @return Logged in or new author object
	 */
	Author function getAuthorSession() {
		// Check if valid author id in session or request respectively
		var oAuthor = variables.requestStorage.get( variables.AUTHOR_KEY, variables.authorService.new() );
		if ( oAuthor.isLoggedIn() ) {
			return oAuthor;
		}

		// Verify we have in secondary storage
		var authorID = variables.cacheStorage.get( "loggedInAuthorID", "" );
		// Check the remember me cookie
		if ( !len( authorID ) ) {
			var remembered = restoreRememberedAuthor();
			if ( !isNull( remembered ) ) {
				return login( remembered, true );
			}
		}

		// If we found an authorID, load it up and check it
		if ( len( authorID ) ) {
			// try to get it with that ID
			var author = variables.authorService.findWhere( { authorID: authorID, isActive: true, isDeleted: false } );
			// If user found? Inflate them back
			if ( !isNull( author ) ) {
				return login( author );
			}
		}

		// return unathenticated user
		return oAuthor;
	}

	/**
	 * Verifies if a user is logged in or not. Required for JWT Services
	 */
	boolean function isLoggedIn() {
		var oAuthor = this.getAuthorSession();
		return oAuthor.isLoaded() && oAuthor.isLoggedIn();
	}

	/**
	 * Logs an authenticated author into the system. Required for JWT services
	 *
	 * By default the login only lasts for the current request (API/token mode). cbSecurity calls this with
	 * a single argument on every JWT-authenticated request, so it MUST NOT create a browser session.
	 * Only the HTML login flow, after all of its gates (password reset, two-factor) have passed,
	 * may pass `persistSession=true` to store the login in the CFID-backed session.
	 *
	 * @author         The author to log in
	 * @persistSession If true, persist the login to the session-backed cache storage used by the HTML admin. Never set this from an API/token login.
	 */
	Author function login( required author, boolean persistSession = false ) {
		// Mark as logged in
		arguments.author.setLoggedIn( true );
		// Store for the duration of the request, API mode
		variables.requestStorage.set( variables.AUTHOR_KEY, arguments.author );
		// A full login replaces any half finished one
		variables.cacheStorage.delete( "passwordVerifiedAuthorID" );
		// Store on the long-lived cache for HTML mode, only when explicitly requested
		if ( arguments.persistSession ) {
			rotateSession();
			variables.cacheStorage.set( "loggedInAuthorID", arguments.author.getAuthorID() );
		}
		return arguments.author;
	}

	/**
	 * Remember, server side, that this visitor passed the password check but is not logged in yet
	 *
	 * @author The author whose password was verified
	 */
	SecurityService function setPasswordVerified( required author ) {
		variables.cacheStorage.set( "passwordVerifiedAuthorID", arguments.author.getAuthorID() );
		return this;
	}

	/**
	 * Did this visitor pass the password check for this author
	 *
	 * @author The author to check
	 */
	boolean function isPasswordVerified( required author ) {
		return variables.cacheStorage.get( "passwordVerifiedAuthorID", "" ) == arguments.author.getAuthorID();
	}

	/**
	 * Delete an author session wether web or api based: Required for JWT services
	 *
	 * @return SecurityService
	 */
	SecurityService function logout() {
		variables.requestStorage.delete( variables.AUTHOR_KEY );
		variables.cacheStorage.clearAll();
		clearRememberedUser();
		variables.cbCSRF.rotate();

		return this;
	}

	/**
	 * Authenticate an author via ContentBox credentials. If the user is not valid an InvalidCredentials is thrown. Required for JWT services
	 *
	 * The usage of the LogThemIn boolean flag is essential for two-factor authentication, where a user is authenticated
	 * but not yet validated by a two-factor mechanism.  Thus, the default is to ONLY authenticate but not log them in yet.
	 *
	 * For our RESTFul API, we can do an authenticate and login at the same time.
	 *
	 * @username  The username to validate
	 * @password  The password to validate
	 * @logThemIn If true, we will log them in automatically, else it will be the caller's job to do so via the `login()` method.
	 *
	 * @return User : The logged in user object
	 *
	 * @throws InvalidCredentials
	 */
	Author function authenticate(
		required username,
		required password,
		boolean logThemIn = false
	) {
		// Find them
		try {
			var oAuthor = variables.authorService.retrieveUserByUsername( arguments.username );
		} catch (EntityNotFound e) {
			variables.log.warn(
					"Invalid username authentication from #getRealIP()# for username: #arguments.username#",
					getHTTPRequestData( false )
				);
			throw(
				type    = "InvalidCredentials",
				message = "Incorrect Credentials Entered"
			);
		}

		// Validate password using bcrypt
		try {
			var isSamePassword = BCryptVerify( arguments.password, oAuthor.getPassword() );
		} catch (any e) {
			var isSamePassword = false;
		}

		// Verify Password
		if ( !isSamePassword ) {
			variables.log.warn(
					"Invalid password authentication from #getRealIP()# for username: #arguments.username#",
					getHTTPRequestData( false )
				);
			throw(
				type    = "InvalidCredentials",
				message = "Incorrect Credentials Entered"
			);
		}

		// Set last login date
		updateAuthorLoginTimestamp( oAuthor );

		// Verify if we need to automatically log them in, usually from a rest call
		if ( arguments.logThemIn ) {
			this.login( oAuthor );
		}

		return oAuthor;
	}

	/**
	 * Leverages bcrypt to do a one way encrypt of a string using our salts
	 *
	 * @string The string to bcrypt
	 */
	string function encryptString( required string ) {
		return BCryptHash( arguments.string, 12 );
	}

	/**
	 * Generate an unguessable lowercase hex string from a random 256 bit key
	 *
	 * @length How many characters, up to 64
	 */
	string function generateSecureToken( required numeric length ) {
		var key = binaryDecode( generateSecretKey( "AES", 256 ), "base64" );
		return left( lCase( binaryEncode( key, "hex" ) ), arguments.length );
	}

	/**
	 * Where a password reset token is stored
	 *
	 * @token The token given to the user
	 */
	private string function getResetTokenCacheKey( required token ) {
		return "reset-token-#hash( arguments.token, "SHA-256" )#";
	}

	/**
	 * This function will store a reset token in hash for the user to pickup on password resets
	 *
	 * @author The author to create the reset token for.
	 */
	string function generateResetToken( required Author author ) {
		var tokenTimeout = variables.settingService.getSetting( "cb_security_password_reset_expiration" );
		// Store Security Token For X minutes
		var token = generateSecureToken( 64 );
		// Only the hash is stored, so reading the cache does not give a usable token
		cache.set(
				getResetTokenCacheKey( token ),
				arguments.author.getAuthorID(),
				tokenTimeout,
				tokenTimeout
			);
		return token;
	}

	/**
	 * Send password reminder email, this verifies that the email is valid and they must click on the token
	 * link in order to reset their password.
	 *
	 * @author      The author to send the reminder to
	 * @adminIssued Was this reset issued by a user or an admin
	 * @issuer      The admin that issued the reset
	 *
	 * @return The mailing results of the password reminder: struct.
	 */
	struct function sendPasswordReminder(
		required Author author,
		boolean adminIssued = false,
		Author issuer
	) {
		// Generate security token
		var token = generateResetToken( arguments.author );

		// get settings
		var settings = variables.settingService.getAllSettings();
		var defaultSite = variables.siteService.getDefaultSite();

		// get mail payload
		var bodyTokens = {
			name       : arguments.author.getFullName(),
			ip         : getRealIP(),
			linkTimeout: settings.cb_security_password_reset_expiration,
			siteName   : defaultSite.getName(),
			linkToken  : CBHelper.linkAdmin( event = "security.verifyReset",
					ssl = settings.cb_admin_ssl ) & "?token=#token#",
			issuedBy   : "",
			issuedEmail: ""
		};

		// Check if an issuer was passed
		if ( !isNull( arguments.issuer ) ) {
			bodyTokens.issuedBy = arguments.issuer.getFullName();
			bodyTokens.issuedEmail = arguments.issuer.getEmail();
		}

		// Build email out
		var mail = variables.mailservice.newMail(
				to         = arguments.author.getEmail(),
				from       = settings.cb_site_outgoingEmail,
				subject    = "#defaultSite.getName()# Password Reset Verification",
				bodyTokens = bodyTokens,
				type       = "html",
				server     = settings.cb_site_mail_server,
				username   = settings.cb_site_mail_username,
				password   = settings.cb_site_mail_password,
				port       = settings.cb_site_mail_smtp,
				useTLS     = settings.cb_site_mail_tls,
				useSSL     = settings.cb_site_mail_ssl
			);

		// Decide template depending if issued by user or admin
		var emailTemplate = "password_verification";
		if ( arguments.adminIssued ) {
			emailTemplate &= "_admin";
		}

		mail.setBody(
				renderer.layout(
						view   = "/contentbox/email_templates/#emailTemplate#",
						layout = "/contentbox/email_templates/layouts/email"
					)
			);

		// send it out
		return mailService.send( mail ).getResults();
	}

	/**
	 * This function validates an incoming pw reset token to figure out their user.
	 * The token is not removed just yet. It will be removed once the password has been reset.
	 *
	 * @token The security token
	 *
	 * @return {error, author}
	 */
	struct function validateResetToken( required token ) {
		var results = { "error": false, "author": "" };
		var cacheKey = getResetTokenCacheKey( arguments.token );
		var authorID = cache.get( cacheKey );

		// If token not found, don't reset and return back
		if ( isNull( authorID ) ) {
			results.error = true;
			return results;
		}

		// Verify the author of the token
		results.author = variables.authorService.get( authorID );
		if ( isNull( results.author ) ) {
			results.error = true;
			return results;
		}

		return results;
	}

	/**
	 * Resets a user's password.
	 *
	 * @token    Security token
	 * @author   The author you are reseting the password for
	 * @password The password you have chosen
	 *
	 * @return {error:boolean, messages:string}
	 */
	struct function resetUserPassword(
		required token,
		required Author author,
		required password
	) {
		var results = { "error": false, "messages": "" };
		var cacheKey = getResetTokenCacheKey( arguments.token );
		var authorID = cache.get( cacheKey );

		// If token not found, don't reset and return back
		if ( isNull( authorID ) ) {
			results.error = true;
			results.messages = "Token does not exist or has expired";
			return results;
		}

		// Verify the author of the token
		if ( arguments.author.getAuthorID() NEQ authorID ) {
			results.error = true;
			results.messages = "Author reset token mismatch";
			return results;
		}

		// Remove token now that we have the data and it has been validated
		cache.clear( cacheKey );

		// get settings
		var settings = settingService.getAllSettings();
		var defaultSite = variables.siteService.getDefaultSite();

		// set it in the user and save reset password
		arguments.author.setPassword( arguments.password );
		arguments.author.setIsPasswordReset( false );
		variables.authorService.save( author = arguments.author, passwordChange = true );

		// get mail payload
		var bodyTokens = {
			name      : arguments.author.getFullName(),
			ip        : getRealIP(),
			linkLogin : CBHelper.linkAdminLogin( ssl = settings.cb_admin_ssl ),
			siteName  : defaultSite.getName(),
			adminEmail: settings.cb_site_email
		};
		var mail = mailservice.newMail(
				to         = arguments.author.getEmail(),
				from       = settings.cb_site_outgoingEmail,
				subject    = "#defaultSite.getName()# Password Reset Completed",
				bodyTokens = bodyTokens,
				type       = "html",
				server     = settings.cb_site_mail_server,
				username   = settings.cb_site_mail_username,
				password   = settings.cb_site_mail_password,
				port       = settings.cb_site_mail_smtp,
				useTLS     = settings.cb_site_mail_tls,
				useSSL     = settings.cb_site_mail_ssl
			);
		// ,body=renderer.$get().externalView(view="/contentbox/email_templates/password_reminder" )
		mail.setBody(
				renderer.layout(
						view   = "/contentbox/email_templates/password_reset",
						layout = "/contentbox/email_templates/layouts/email"
					)
			);
		// send it out
		mailService.send( mail );

		return results;
	}

	/**
	 * Check to authorize a user to view a content entry or page
	 *
	 * @content  The content object
	 * @password The password to check
	 */
	boolean function authorizeContent( required content, required password ) {
		// Validate Password
		if ( compare( arguments.content.getPasswordProtection(), arguments.password ) EQ 0 ) {
			// Set simple validation
			cacheStorage.set(
					"protection-#hash( arguments.content.getSlug() )#",
					getContentProtectedHash( arguments.content )
				);
			return true;
		}

		return false;
	}

	/**
	 * Checks Whether a content entry or page is protected and user has credentials for it
	 *
	 * @content The content object to check
	 */
	boolean function isContentViewable( required content ) {
		var protectedHash = cacheStorage.get( "protection-#hash( arguments.content.getSlug() )#", "" );
		// check hash against validated content
		if (
			compare(
					protectedHash,
					getContentProtectedHash( arguments.content )
				) EQ
				0
		) {
			return true;
		}
		return false;
	}

	/**
	 * Has the administrator enabled "remember me"
	 */
	boolean function isRememberMeAllowed() {
		return !!variables.settingService.getSetting( "cb_security_rememberme_allow" );
	}

	/**
	 * Remember this browser for an author, for the number of days the administrator chose
	 *
	 * @author The author to remember
	 */
	SecurityService function rememberUser( required author ) {
		clearRememberedUser();

		if ( !isRememberMeAllowed() ) {
			return this;
		}

		var days = variables.settingService.getSetting( "cb_security_rememberme_days" );
		setTokenCookie(
			variables.REMEMBER_COOKIE,
			variables.rememberTokenService.createToken( arguments.author, days ).rawToken,
			days
		);

		return this;
	}

	/**
	 * Get the author of a valid remember me cookie. The token is replaced by a new one.
	 *
	 * @return The author, or null if there is no valid cookie
	 */
	any function restoreRememberedAuthor() {
		var rawToken = variables.cookieStorage.get( variables.REMEMBER_COOKIE, "" );

		if ( !len( rawToken ) || !isRememberMeAllowed() ) {
			return;
		}

		try {
			var oAuthor = variables.rememberTokenService.validateToken( rawToken ).getAuthor();
		} catch ( "RememberToken.Invalid" e ) {
			clearRememberedUser();
			return;
		}

		// Rotate: a token can only be used once
		rememberUser( oAuthor );

		return oAuthor;
	}

	/**
	 * Forget this browser: delete its token and cookie
	 */
	SecurityService function clearRememberedUser() {
		var rawToken = variables.cookieStorage.get( variables.REMEMBER_COOKIE, "" );

		if ( len( rawToken ) ) {
			variables.rememberTokenService.revokeToken( rawToken );
			variables.cookieStorage.delete( variables.REMEMBER_COOKIE );
		}

		return this;
	}

	/**
	 * Is it safe to redirect to this address: only addresses on this site are
	 *
	 * @target The address, relative to the root or absolute
	 */
	boolean function isSafeRedirect( required string target ) {
		// Browsers read a backslash as a slash, and ignore control characters
		if ( !len( arguments.target ) || reFind( "[[:cntrl:]\\]", arguments.target ) ) {
			return false;
		}
		if ( reFind( "^/($|[^/])", arguments.target ) ) {
			return true;
		}
		var parts = reFindNoCase( "^https?://([^/?##]*)", arguments.target, 1, true );
		return arrayLen( parts.match ) > 1 && parts.match[ 2 ] == cgi.http_host;
	}

	/**
	 * Set a token cookie that scripts cannot read, and that is only sent over SSL if the request used it
	 *
	 * @name     The cookie name
	 * @rawToken The raw token
	 * @days     The days it lives
	 */
	SecurityService function setTokenCookie(
		required string name,
		required string rawToken,
		required numeric days
	) {
		variables.cookieStorage.set(
			name     = arguments.name,
			value    = arguments.rawToken,
			expires  = arguments.days,
			secure   = isRequestSecure(),
			httpOnly = true,
			samesite = "lax"
		);
		return this;
	}

	/**
	 * Did this request arrive over SSL, directly or through a proxy
	 */
	boolean function isRequestSecure() {
		var headers = getHTTPRequestData( false ).headers;
		return listFindNoCase( "on,yes,true", cgi.https ) > 0 || ( headers[ "X-Forwarded-Proto" ] ?: "" ) == "https";
	}

	/**
	 * Give the visitor a new session ID on login, so a session ID planted beforehand is useless
	 */
	private function rotateSession() {
		var storage = duplicate( variables.cacheStorage.getStorage() );
		var data    = duplicate( session );

		variables.cacheStorage.removeStorage();
		sessionRotate();
		structAppend( session, data, false );

		for ( var key in storage ) {
			variables.cacheStorage.set( key, storage[ key ] );
		}
	}

	/**
	 * ContentBox encryption
	 *
	 * @encValue value to encrypt
	 */
	string function encryptIt( required encValue ) {
		// if empty just return it
		if ( !len( arguments.encValue ) ) {
			return arguments.encValue;
		}
		return encrypt(
			arguments.encValue,
			getEncryptionKey(),
			"BLOWFISH",
			"HEX"
		);
	}

	/**
	 * ContentBox Decryption
	 *
	 * @decValue value to decrypt
	 */
	string function decryptIt( required decValue ) {
		if ( !len( arguments.decValue ) ) {
			return arguments.decValue;
		}
		return decrypt(
			arguments.decValue,
			getEncryptionKey(),
			"BLOWFISH",
			"HEX"
		);
	}

	/**
	 * Verifies we have a salt in our installation
	 * if not, it will generate a new cb_enc_key
	 */
	string function getEncryptionKey() {
		// Is the encryption key loaded?
		if ( len( variables.encryptionKey ) ) {
			return variables.encryptionKey;
		}

		// Verify we have one in the installation, else generate one
		var oSetting = settingService.findWhere( { name: "cb_enc_key" } );

		// if no key, then create it for this ContentBox installation
		if ( isNull( oSetting ) ) {
			oSetting = settingService.new(
					{
						name : "cb_enc_key",
						value: generateSecretKey( "BLOWFISH" )
					}
				);
			settingService.save( entity = oSetting );
			log.info( "Registered new cookie encryption key" );
		}

		// Seed it locally, so we do not ask the DB again
		variables.encryptionKey = oSetting.getValue();

		// Return it.
		return oSetting.getValue();
	}

	/**
	 * The IP address of the client. Proxy headers come from the client, so a value is only used
	 * if it is shaped like an IP address.
	 *
	 * @return An IP address, 127.0.0.1 if none is found
	 */
	function getRealIP() {
		var headers    = getHTTPRequestData( false ).headers;
		var candidates = [];

		// When going through a proxy, the IP can be a delimited list
		if ( structKeyExists( headers, "x-cluster-client-ip" ) ) {
			arrayAppend( candidates, listLast( headers[ "x-cluster-client-ip" ] ) );
		}
		if ( structKeyExists( headers, "X-Forwarded-For" ) ) {
			arrayAppend( candidates, listFirst( headers[ "X-Forwarded-For" ] ) );
		}
		arrayAppend( candidates, listFirst( cgi.remote_addr ) );

		for ( var candidate in candidates ) {
			if ( isIPAddress( trim( candidate ) ) ) {
				return trim( candidate );
			}
		}

		return "127.0.0.1";
	}

	/**
	 * Is the value shaped like an IPv4 address (with an optional port) or an IPv6 address
	 *
	 * @address The value to check
	 */
	boolean function isIPAddress( required string address ) {
		return reFindNoCase( "^([0-9]{1,3}\.){3}[0-9]{1,3}(:[0-9]{1,5})?$", arguments.address ) > 0
		|| reFindNoCase( "^[0-9a-f]{0,4}:[0-9a-f]{0,4}:[0-9a-f:.]{0,41}$", arguments.address ) > 0;
	}

	/**
	 * Get password content protected salt
	 *
	 * @content The content object
	 */
	private string function getContentProtectedHash( required content ) {
		return hash(
			arguments.content.getSlug() & arguments.content.getPasswordProtection(),
			"SHA-256"
		);
	}

}