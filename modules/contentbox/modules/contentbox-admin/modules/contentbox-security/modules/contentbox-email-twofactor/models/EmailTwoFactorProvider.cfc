/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Provides email two factor authentication. This provider leverages the `template` cache
 * to store unique tokens.
 */
component
	extends   ="contentbox.models.security.twofactor.BaseTwoFactorProvider"
	implements="contentbox.models.security.twofactor.ITwoFactorProvider"
	singleton
	threadsafe
{
	// DI
	property name="mailService" inject="mailService@cbmailservices";

	property name="cache" inject="cachebox:template";
	// Static Variables
	variables.ALLOW_TRUSTED_DEVICE = true;
	variables.TOKEN_TIMEOUT = 5;
	variables.TOKEN_MAX_ATTEMPTS = 5;

	/**
	 * Constructor
	 */
	function init() {
		return this;
	}

	/**
	 * Get the internal name of the provider
	 */
	function getName() {
		return "email";
	}

	/**
	 * Get the display name of the provider
	 */
	function getDisplayName() {
		return "Email";
	}

	/**
	 * Returns html to display to the user for required two-factor fields
	 */
	function getAuthorSetupForm( required author ) {
		return "
            <label class=""control-label"" for=""email"">Email: </label>
            <input class=""form-control"" disabled type=""email"" id=""email"" name=""email"" value=""#author.getEmail()#"" />
        ";
	}

	/**
	 * Get the display help for the provider.  Used in the UI setup screens for the author
	 */
	function getAuthorSetupHelp( required author ) {
		return "Make sure you have a valid email address setup in your author details.  We will use this email account
			to send you verification tokens to increase your account's security.";
	}

	/**
	 * Get the display help for the provider.  Used in the UI verification screen.
	 */
	function getVerificationHelp() {
		return "Please enter the verification code that was sent to your account email address.";
	}

	/**
	 * Get the author options form. This will be sent for saving. You can listen to save operations by
	 * listening to the event 'cbadmin_onAuthorTwoFactorSaveOptions'
	 */
	function getAuthorOptions() {
		return "";
	}

	/**
	 * If true, then ContentBox will set a tracking cookie for the authentication provider user browser.
	 * If the user, logs in and the device is within the trusted timespan, then no two-factor authentication validation will occur.
	 */
	boolean function allowTrustedDevice() {
		return variables.ALLOW_TRUSTED_DEVICE;
	}

	/**
	 * This function will store a validation token in hash for the user to validate on
	 *
	 * @author The author to create the token for.
	 */
	string function generateValidationToken( required author ) {
		var token = uCase( variables.securityService.generateSecureToken( 6 ) );
		// One code per author, stored hashed, a new one replaces the last
		storeChallenge(
			arguments.author,
			{
				"hash"     : hash( token, "SHA-256" ),
				"attempts" : 0,
				"expires"  : dateAdd( "n", variables.TOKEN_TIMEOUT, now() )
			}
		);
		return token;
	}

	/**
	 * Send a challenge via the 2 factor auth implementation.
	 * The return must be a struct with an error boolean bit and a messages string
	 *
	 * @author The author to challenge
	 *
	 * @return struct:{ error:boolean, messages=string }
	 */
	struct function sendChallenge( required author ) {
		var results = { "error": false, "messages": "" };
		var settings = getAllSettings();
		var site = getDefaultSite();

		try {
			var token = generateValidationToken( arguments.author );

			// Build body tokens
			var bodyTokens = {
				name        : arguments.author.getFullName(),
				email       : arguments.author.getEmail(),
				username    : arguments.author.getUsername(),
				ip          : variables.securityService.getRealIP(),
				tokenTimeout: TOKEN_TIMEOUT,
				token       : token,
				siteName    : site.getName()
			};

			// Build email out
			var mail = variables.mailservice.newMail(
					to         = arguments.author.getEmail(),
					from       = settings.cb_site_outgoingEmail,
					subject    = "#site.getName()# Two Factor Validation",
					bodyTokens = bodyTokens,
					type       = "html",
					server     = settings.cb_site_mail_server,
					username   = settings.cb_site_mail_username,
					password   = settings.cb_site_mail_password,
					port       = settings.cb_site_mail_smtp,
					useTLS     = settings.cb_site_mail_tls,
					useSSL     = settings.cb_site_mail_ssl
				);
			mail.setBody(
					variables.renderer.layout(
							layout = "/contentbox/email_templates/layouts/email",
							view   = "contentbox-email-twofactor/emails/verification"
						)
				);

			// send it out
			var mailResults = variables
				.mailService
				.send( mail )
				.getResults();

			// Check for errors
			if ( mailResults.error ) {
				results.error = true;
				results.messages = arrayToList( mailResults.messages );
			} else {
				results.messages = "Validation code sent!";
			}
		}// Send it to the user
		 catch (Any e) {
			results.error = true;
			results.messages = "Error Sending Email Challenge: #e.message# #e.detail#";
			// Log this.
			variables.log.error(
					"Error Sending Email Challenge: #e.message# #e.detail#",
					e
				);
		}

		return results;
	}

	/**
	 * Verify the challenge
	 *
	 * @code   The verification code
	 * @author The author to verify challenge
	 *
	 * @return struct:{ error:boolean, messages:string }
	 */
	struct function verifyChallenge( required string code, required author ) {
		var results = { "error": false, "messages": "" };
		var challenge = variables.cache.get( getChallengeKey( arguments.author ) );

		// Verify it exists and is valid
		if ( !isNull( challenge ) && dateCompare( now(), challenge.expires ) < 0 ) {
			if ( challenge.hash == hash( uCase( trim( arguments.code ) ), "SHA-256" ) ) {
				results.messages = "Code validated!";
				return results;
			}
			// Too many wrong guesses kill the code
			challenge.attempts++;
			if ( challenge.attempts >= variables.TOKEN_MAX_ATTEMPTS ) {
				variables.cache.clear( getChallengeKey( arguments.author ) );
			} else {
				storeChallenge( arguments.author, challenge );
			}
		}

		results.error = true;
		results.messages = "Invalid code. Please try again!";
		return results;
	}

	/**
	 * This method is called once a two factor challenge is accepted and valid.
	 * Meaning the user has completed the validation and will be logged in to ContentBox now.
	 *
	 * @code   The verification code
	 * @author The author to verify challenge
	 */
	function finalize( required string code, required author ) {
		// clear out the codes
		variables.cache.clear( getChallengeKey( arguments.author ) );
	}

	/*********************************** PRIVATE ***********************************/

	/**
	 * The cache key holding an author's pending code
	 *
	 * @author The author the code belongs to
	 */
	private string function getChallengeKey( required author ) {
		return "email-twofactor-challenge-#arguments.author.getAuthorID()#";
	}

	/**
	 * Cache an author's pending code
	 *
	 * @author    The author the code belongs to
	 * @challenge The code hash, wrong attempts and expiry date
	 */
	private function storeChallenge( required author, required struct challenge ) {
		variables.cache.set(
				getChallengeKey( arguments.author ),
				arguments.challenge,
				variables.TOKEN_TIMEOUT,
				variables.TOKEN_TIMEOUT
			);
	}

}