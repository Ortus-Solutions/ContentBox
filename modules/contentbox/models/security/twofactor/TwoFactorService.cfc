/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Manages Two Factor Authenticators
 */
component accessors="true" threadSafe singleton {
	// DI
	property name="settingService" inject="settingService@contentbox";

	property name="securityService" inject="securityService@contentbox";

	property name="authorService" inject="authorService@contentbox";

	property name="cookieStorage" inject="cookieStorage@cbStorages";

	property name="rememberTokenService" inject="rememberTokenService@contentbox";

	property name="log" inject="logbox:logger:{this}";

	/**
	 * Providers registry
	 */
	property name="providers" type="struct";
	// Static Properties

	variables.TRUSTED_DEVICE_COOKIE = "contentbox_2factor_device";

	/**
	 * Constructor
	 *
	 * @wirebox.inject wirebox
	 */
	TwoFactorService function init( required wirebox ) {
		// init providers
		variables.providers = {};

		// store factory
		variables.wirebox = arguments.wirebox;

		return this;
	}

	/**
	 * Are we forcing global two factor authentication
	 */
	boolean function isForceTwoFactorAuth() {
		// Doing !! to force a boolean
		return !!settingService.getSetting( "cb_security_2factorAuth_force" );
	}

	/**
	 * Get the default system provider name
	 */
	string function getDefaultProvider() {
		return settingService.getSetting( "cb_security_2factorAuth_provider" );
	}

	/**
	 * Get the default system provider object
	 */
	contentbox.models.security.twofactor.ITwoFactorProvider function getDefaultProviderObject() {
		return getProvider( getDefaultProvider() );
	}

	/**
	 * Get the default system trusted device timespan
	 */
	numeric function getTrustedDeviceTimespan() {
		return settingService.getSetting( "cb_security_2factorAuth_trusted_days" );
	}

	/**
	 * Register a new two factor authenticator in ContentBox
	 *
	 * @provider The provider instance to register
	 */
	TwoFactorService function registerProvider(
		required contentbox.models.security.twofactor.ITwoFactorProvider provider
	) {
		variables.providers[ arguments.provider.getName() ] = arguments.provider;
		return this;
	}

	/**
	 * UnRegister a provider in ContentBox
	 *
	 * @name The name of the provider to unregister
	 */
	TwoFactorService function unRegisterProvider( required name ) {
		structDelete( variables.providers, arguments.name );
		return this;
	}

	/**
	 * Get an array of registered provider names in alphabetical order
	 */
	array function getRegisteredProviders() {
		return listToArray(
			listSort( structKeyList( variables.providers ), "textnocase" )
		);
	}

	/**
	 * Get an array of registered provider names in alphabetical order with their display names
	 */
	array function getRegisteredProvidersMap() {
		var aProviders = getRegisteredProviders();
		var result = [];
		for ( var thisProvider in aProviders ) {
			arrayAppend(
				result,
				{
					name       : thisProvider,
					displayName: variables.providers[ thisProvider ].getDisplayName()
				}
			);
		}
		return result;
	}

	/**
	 * Get a registered provider instance
	 *
	 * @name The name of the provider
	 */
	contentbox.models.security.twofactor.ITwoFactorProvider function getProvider( required name ) {
		return variables.providers[ arguments.name ];
	}

	/**
	 * Check if an provider exists or not
	 *
	 * @name The name of the provider
	 */
	boolean function hasProvider( required name ) {
		return structKeyExists( variables.providers, arguments.name );
	}

	/**
	 * Set a trusted device cookie for a user, usually called if the two factor authentication was valid.
	 *
	 * @trustedID The author ID to trust on this browser
	 */
	TwoFactorService function setTrustedDevice( required trustedID ) {
		var days = val( getTrustedDeviceTimespan() );

		if ( !days ) {
			return this;
		}

		forgetTrustedDevice();
		securityService.setTokenCookie(
			variables.TRUSTED_DEVICE_COOKIE,
			rememberTokenService.createToken( authorService.get( arguments.trustedID ), days, "device" ).rawToken,
			days
		);
		return this;
	}

	/**
	 * Verify if this browser is trusted for the author. A trusted browser gets a new token.
	 *
	 * @trustedID The author ID to verify
	 */
	boolean function isTrustedDevice( required trustedID ) {
		var rawToken = cookieStorage.get( variables.TRUSTED_DEVICE_COOKIE, "" );

		if ( !len( rawToken ) || !val( getTrustedDeviceTimespan() ) ) {
			return false;
		}

		try {
			var trusted = rememberTokenService.validateToken( rawToken, "device" ).getAuthor().getAuthorID() == arguments.trustedID;
		} catch ( "RememberToken.Invalid" e ) {
			var trusted = false;
		}

		if ( trusted ) {
			setTrustedDevice( arguments.trustedID );
		} else {
			forgetTrustedDevice();
		}

		return trusted;
	}

	/**
	 * Delete the trusted device token and cookie of this browser
	 */
	private function forgetTrustedDevice() {
		var rawToken = cookieStorage.get( variables.TRUSTED_DEVICE_COOKIE, "" );

		if ( len( rawToken ) ) {
			rememberTokenService.revokeToken( rawToken );
			cookieStorage.delete( variables.TRUSTED_DEVICE_COOKIE );
		}
	}

	/**
	 * Can we challenge this author for two factor authentication
	 *
	 * @author The author to challenge or not
	 */
	boolean function canChallenge( required author ) {
		var oProvider = getProvider( getDefaultProvider() );
		var results = false;
		if (
			isForceTwoFactorAuth() ||
				arguments.author// Verify if user has two factor auth enabled
					.getIs2FactorAuth()
		) {
			// Verify if using trusted device options and if device is trusted
			if ( oProvider.allowTrustedDevice() && isTrustedDevice( arguments.author.getAuthorID() ) ) {
				results = false;
			} else {
				results = true;
			}
		}

		// If we got here, we can't challenge, allow them to continue.
		return results;
	}

	/**
	 * Leverage the default provider to send a challenge to the specific user.
	 * The return is a structure containing an error flag and a messages string.
	 *
	 * @author The author to challenge
	 *
	 * @return struct:{ error:boolean, messages:string }
	 */
	struct function sendChallenge( required author ) {
		return getProvider( getDefaultProvider() ).sendChallenge( arguments.author );
	}

	/**
	 * Leverage the default provider to verify a challenge for the specific user.
	 * The return is a structure containing an error flag and a messages string.
	 *
	 * @code   The verification code
	 * @author The author to verify challenge
	 *
	 * @return struct:{ error:boolean, messages:string }
	 */
	struct function verifyChallenge( required string code, required author ) {
		return getProvider( getDefaultProvider() ).verifyChallenge( arguments.code, arguments.author );
	}

}