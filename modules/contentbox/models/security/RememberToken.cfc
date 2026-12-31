/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * A remembered browser. Only the SHA-256 hash of the token is stored, the raw value lives in the browser cookie.
 */
component
	persistent="true"
	table     ="cb_rememberToken"
	entityName="cbRememberToken"
	extends   ="contentbox.models.BaseEntity"
{

	/**********************************************************************
	 * **							PROPERTIES
	 **********************************************************************/

	property
		name="rememberTokenID"
		column="rememberTokenID"
		fieldtype="id"
		generator="uuid"
		length="36"
		ormtype="string"
		update="false";

	property
		name="token"
		column="token"
		notnull="true"
		length="64"
		unique="true"
		default="";

	/**
	 * What the token is for: `login` or `device` (two factor trusted device)
	 */
	property
		name="tokenType"
		column="tokenType"
		notnull="true"
		length="20"
		default="login";

	property
		name="expiration"
		column="expiration"
		notnull="true"
		type="date"
		ormtype="timestamp";

	property
		name="lastUsed"
		column="lastUsed"
		notnull="false"
		type="date"
		ormtype="timestamp";

	/**********************************************************************
	 * **							RELATIONSHIPS
	 **********************************************************************/

	property
		name="author"
		notnull="true"
		cfc="contentbox.models.security.Author"
		fieldtype="many-to-one"
		fkcolumn="FK_authorID"
		lazy="false";

	/**********************************************************************
	 * **							PK+CONSTRAINTS
	 **********************************************************************/

	this.pk = "rememberTokenID";

	this.memento = {
		defaultIncludes : [ "tokenType", "expiration", "lastUsed" ],
		defaultExcludes : [ "" ],
		neverInclude    : [ "token" ]
	};

	/**
	 * Constructor
	 */
	function init() {
		variables.token     = "";
		variables.tokenType = "login";

		super.init();

		return this;
	}

	/**
	 * Has the token passed its expiration date
	 */
	boolean function isExpired() {
		return dateCompare( variables.expiration, now(), "s" ) < 0;
	}

}
