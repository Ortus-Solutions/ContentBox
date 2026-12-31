/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Creates, validates and revokes remembered browser tokens
 */
component extends="cborm.models.VirtualEntityService" singleton {

	/**
	 * Constructor
	 */
	function init() {
		super.init( entityName = "cbRememberToken" );
		return this;
	}

	/**
	 * Create a new token for an author
	 *
	 * @author    The author to remember
	 * @days      The days until the token expires, kept between 1 and 365
	 * @tokenType `login` or `device`
	 *
	 * @return { rawToken, token } The raw value for the cookie and the persisted entity
	 */
	struct function createToken(
		required any author,
		required numeric days,
		string tokenType = "login"
	) {
		var rawToken = "cbr_" & generateSecretKey( "AES", 256 );
		var oToken   = new( {
			token      : hashToken( rawToken ),
			tokenType  : arguments.tokenType,
			expiration : dateAdd( "d", max( 1, min( 365, int( arguments.days ) ) ), now() ),
			author     : arguments.author
		} );

		save( oToken );

		return { rawToken : rawToken, token : oToken };
	}

	/**
	 * Validate a raw token and stamp its last use
	 *
	 * @rawToken  The value from the cookie
	 * @tokenType `login` or `device`
	 *
	 * @throws RememberToken.Invalid If the token is unknown, expired or its author cannot sign in
	 */
	RememberToken function validateToken( required string rawToken, string tokenType = "login" ) {
		var oToken = findWhere( { token : hashToken( arguments.rawToken ), tokenType : arguments.tokenType } );

		if (
			isNull( oToken ) ||
			oToken.isExpired() ||
			!oToken.getAuthor().getIsActive() ||
			oToken.getAuthor().getIsDeleted() ||
			oToken.getAuthor().getIsPasswordReset()
		) {
			throw( type = "RememberToken.Invalid", message = "Invalid remember token" );
		}

		oToken.setLastUsed( now() );
		save( oToken );

		return oToken;
	}

	/**
	 * Delete a token
	 *
	 * @rawToken The value from the cookie
	 *
	 * @return True if a token was deleted
	 */
	boolean function revokeToken( required string rawToken ) {
		return deleteTokens( "token = :value", { value : hashToken( arguments.rawToken ) } ) > 0;
	}

	/**
	 * Delete every token of one author
	 *
	 * @authorID The author
	 *
	 * @return The number of tokens deleted
	 */
	numeric function revokeTokensForAuthor( required string authorID ) {
		return deleteTokens( "FK_authorID = :value", { value : arguments.authorID } );
	}

	/**
	 * Delete every token in the installation
	 *
	 * @return The number of tokens deleted
	 */
	numeric function revokeAllTokens() {
		return deleteTokens();
	}

	/**
	 * Delete the expired tokens
	 *
	 * @return The number of tokens deleted
	 */
	numeric function purgeExpiredTokens() {
		return deleteTokens( "expiration < :value", { value : { value : now(), cfsqltype : "cf_sql_timestamp" } } );
	}

	/**
	 * Bulk delete tokens
	 *
	 * @where  An optional SQL condition
	 * @params The bindings for the condition
	 *
	 * @return The number of tokens deleted
	 */
	private numeric function deleteTokens( string where = "", struct params = {} ) {
		var sql = "DELETE FROM cb_rememberToken";
		if ( len( arguments.where ) ) {
			sql &= " WHERE " & arguments.where;
		}

		transaction {
			queryExecute( sql, arguments.params, { result : "local.deleted" } );
		}

		return local.deleted.recordCount ?: 0;
	}

	/**
	 * Hash a raw token for storage and lookup
	 *
	 * @rawToken The raw value
	 */
	private string function hashToken( required string rawToken ) {
		return hash( arguments.rawToken, "SHA-256" );
	}

}
