/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Sets up a fresh ContentBox installation: the administrator, the default site, the
 * global settings and the security rules. It replaces the old web installer and is
 * used by the CLI (`contentbox setup`), by the environment variables at boot (Docker,
 * Express, WAR) and by any code that needs to provision ContentBox.
 *
 * The database schema must already exist (migrations). Running setup twice is safe,
 * the second run changes nothing.
 */
component accessors="true" singleton {

	// DI
	property name="siteService" inject="siteService@contentbox";
	property name="authorService" inject="authorService@contentbox";
	property name="settingService" inject="settingService@contentbox";
	property name="roleService" inject="roleService@contentbox";
	property name="securityRuleService" inject="securityRuleService@contentbox";
	property name="coldbox" inject="coldbox";
	property name="log" inject="logbox:logger:{this}";

	/**
	 * The options setup() understands, with the environment variable that fills each one
	 * and the default used when it is not sent. A key with no default is required.
	 */
	this.MIN_PASSWORD_LENGTH = 8;

	this.OPTIONS = [
		{ key : "adminUsername", env : "CONTENTBOX_ADMIN_USERNAME", required : true },
		{ key : "adminEmail", env : "CONTENTBOX_ADMIN_EMAIL", required : true },
		{ key : "adminPassword", env : "CONTENTBOX_ADMIN_PASSWORD", required : true, secret : true },
		{ key : "adminFirstName", env : "CONTENTBOX_ADMIN_FIRSTNAME", default : "Admin" },
		{ key : "adminLastName", env : "CONTENTBOX_ADMIN_LASTNAME", default : "User" },
		{ key : "siteName", env : "CONTENTBOX_SITE_NAME", default : "My ContentBox Site" },
		{ key : "siteTagLine", env : "CONTENTBOX_SITE_TAGLINE", default : "" },
		{ key : "siteDescription", env : "CONTENTBOX_SITE_DESCRIPTION", default : "" },
		{ key : "siteKeywords", env : "CONTENTBOX_SITE_KEYWORDS", default : "" },
		{ key : "siteDomain", env : "CONTENTBOX_SITE_DOMAIN", default : "127.0.0.1" },
		{ key : "siteDomainRegex", env : "CONTENTBOX_SITE_DOMAIN_REGEX", default : "" },
		{ key : "siteEmail", env : "CONTENTBOX_SITE_EMAIL", default : "" },
		{ key : "siteOutgoingEmail", env : "CONTENTBOX_SITE_OUTGOING_EMAIL", default : "" },
		{ key : "mailServer", env : "CONTENTBOX_MAIL_SERVER", default : "" },
		{ key : "mailUsername", env : "CONTENTBOX_MAIL_USERNAME", default : "" },
		{ key : "mailPassword", env : "CONTENTBOX_MAIL_PASSWORD", default : "", secret : true },
		{ key : "mailSmtp", env : "CONTENTBOX_MAIL_SMTP", default : "25" },
		{ key : "mailTls", env : "CONTENTBOX_MAIL_TLS", default : "false" },
		{ key : "mailSsl", env : "CONTENTBOX_MAIL_SSL", default : "false" }
	];

	/**
	 * Constructor
	 */
	SetupService function init(){
		return this;
	}

	/**
	 * Has ContentBox already been set up? True once the `cb_active` flag is set,
	 * which is the very last step of setup().
	 */
	boolean function isSetup(){
		return variables.settingService.isCBReady();
	}

	/**
	 * Can the environment variables provide everything setup() requires?
	 * Used at boot to decide if there is anything to do.
	 */
	boolean function hasEnvironmentOptions(){
		return this.OPTIONS
			.filter( ( o ) => structKeyExists( o, "required" ) && o.required )
			.every( ( o ) => len( readSetting( o.env ) ) > 0 );
	}

	/**
	 * Read the setup options from the environment variables (see this.OPTIONS).
	 *
	 * @return A struct of option name to value, only the ones that are set
	 */
	struct function getOptionsFromEnvironment(){
		var results = {};
		this.OPTIONS.each( ( o ) => {
			var value = readSetting( o.env );
			if ( !o.keyExists( "secret" ) ) {
				value = trim( value );
			}
			if ( len( value ) ) {
				results[ o.key ] = value;
			}
		} );
		return results;
	}

	/**
	 * Set up ContentBox. Safe to run again: if ContentBox is already set up nothing is changed.
	 *
	 * @options A struct of options, see this.OPTIONS for the keys. adminUsername, adminEmail and adminPassword are required.
	 *
	 * @return A struct: { alreadySetup : boolean, adminUsername : string, siteSlug : string }
	 *
	 * @throws SetupService.InvalidOptions when a required option is missing or invalid
	 */
	struct function setup( required struct options ){
		if ( isSetup() ) {
			variables.log.info( "ContentBox is already set up, nothing to do" );
			return { "alreadySetup" : true };
		}

		var opts = normalize( arguments.options );
		validate( opts );

		transaction {
			var author = createAuthor( opts );
			var site   = createSite( opts );
			createSettings( opts );
			// Global security rules, from data/securityRules.json
			variables.securityRuleService.resetRules();
			// ContentBox is now online, this must stay the last write
			variables.settingService.activateCB();
		}

		// The site was saved before the settings were, so the cached settings are stale
		variables.settingService.flushSettingsCache();

		// Reload the security rules into the firewall, if it is loaded yet
		try {
			variables.coldbox
				.getInterceptorService()
				.getInterceptor( "cbsecurity@global" )
				.configure();
		} catch ( any e ) {
			variables.log.warn( "The security firewall was not reloaded after setup: #e.message#" );
		}

		variables.log.info( "ContentBox setup complete, admin [#opts.adminUsername#], site [#site.getSlug()#]" );

		return {
			"alreadySetup"  : false,
			"adminUsername" : author.getUsername(),
			"siteSlug"      : site.getSlug()
		};
	}

	/************************** PRIVATE ***************************/

	/**
	 * Read a setting from the environment variables first, then the Java system properties
	 * (MiniServer loads its .env file as system properties). Returns an empty string if not set.
	 *
	 * @name The variable name
	 */
	private string function readSetting( required string name ){
		var javaSystem = createObject( "java", "java.lang.System" );
		var value      = javaSystem.getenv( arguments.name );
		if ( isNull( value ) ) {
			value = javaSystem.getProperty( arguments.name );
		}
		// Raw: secrets must be kept as they were typed, the callers trim the options that are not secrets
		return isNull( value ) ? "" : value;
	}

	/**
	 * Merge the incoming options with the defaults and trim the strings
	 */
	private struct function normalize( required struct options ){
		var results = {};
		this.OPTIONS.each( ( o ) => {
			var value = arguments.o.keyExists( "default" ) ? arguments.o.default : "";
			if ( options.keyExists( o.key ) && !isNull( options[ o.key ] ) ) {
				value = options[ o.key ];
			}
			// Passwords are kept verbatim, a leading or trailing space is part of them
			results[ o.key ] = ( isSimpleValue( value ) && !o.keyExists( "secret" ) ) ? trim( value ) : value;
		} );

		// The domain regex defaults to the domain, escaped
		if ( !len( results.siteDomainRegex ) ) {
			results.siteDomainRegex = reReplace( results.siteDomain, "([.\\\\+*?\[^\]$(){}=!<>|:-])", "\\\1", "all" );
		}
		// Notification emails default to the admin email
		if ( !len( results.siteEmail ) ) {
			results.siteEmail = results.adminEmail;
		}
		if ( !len( results.siteOutgoingEmail ) ) {
			results.siteOutgoingEmail = results.siteEmail;
		}

		return results;
	}

	/**
	 * Does a password meet the password rules of ContentBox?
	 */
	private boolean function isStrongPassword( required string password ){
		return len( arguments.password ) >= this.MIN_PASSWORD_LENGTH
		&& reFind( "[0-9]", arguments.password )
		&& reFind( "[A-Z]", arguments.password )
		&& reFind( "[a-z]", arguments.password )
		&& reFind( "[^0-9A-Za-z]", arguments.password );
	}

	/**
	 * Throw if a required option is missing or the email is not valid
	 */
	private void function validate( required struct opts ){
		var errors = [];

		this.OPTIONS.each( ( o ) => {
			if ( structKeyExists( o, "required" ) && o.required && !len( opts[ o.key ] ) ) {
				errors.append( "[#o.key#] is required (environment variable #o.env#)" );
			}
		} );

		if ( len( opts.adminEmail ) && !isValid( "email", opts.adminEmail ) ) {
			errors.append( "[adminEmail] is not a valid email address" );
		}

		// The same rules as the author password editor: 8 or more characters with a digit, an upper and a lower case letter and a symbol
		if ( len( opts.adminPassword ) && !isStrongPassword( opts.adminPassword ) ) {
			errors.append(
				"[adminPassword] must be at least #this.MIN_PASSWORD_LENGTH# characters with a digit, an uppercase letter, a lowercase letter and a special character"
			);
		}

		if ( errors.len() ) {
			throw(
				type    = "SetupService.InvalidOptions",
				message = "ContentBox cannot be set up: " & errors.toList( "; " ),
				detail  = errors.toList( chr( 10 ) )
			);
		}
	}

	/**
	 * Create the administrator. The password is hashed by the author service when the author is new.
	 */
	private function createAuthor( required struct opts ){
		var oAuthor = variables.authorService
			.new(
				properties = {
					"firstName" : opts.adminFirstName,
					"lastName"  : opts.adminLastName,
					"email"     : opts.adminEmail,
					"username"  : opts.adminUsername,
					"password"  : opts.adminPassword
				},
				ignoreTargetLists = true
			)
			.setIsActive( true )
			.setRole( variables.roleService.findByRole( "Administrator" ) );

		return variables.authorService.save( oAuthor );
	}

	/**
	 * Create the default site
	 */
	private function createSite( required struct opts ){
		var oSite = variables.siteService.new( {
			"name"               : opts.siteName,
			"slug"               : "default",
			"description"        : opts.siteDescription,
			"keywords"           : opts.siteKeywords,
			"domain"             : opts.siteDomain,
			"domainRegex"        : opts.siteDomainRegex,
			"domainAliases"      : "[]",
			"tagline"            : opts.siteTagLine,
			"homepage"           : "cbBlog",
			"isBlogEnabled"      : true,
			"isSitemapEnabled"   : true,
			"poweredByHeader"    : true,
			"adminBar"           : true,
			"isSSL"              : false,
			"activeTheme"        : "default",
			"notificationEmails" : opts.siteEmail
		} );
		return variables.siteService.save( oSite );
	}

	/**
	 * Save the global settings
	 */
	private void function createSettings( required struct opts ){
		var settings = {
			"cb_site_email"         : opts.siteEmail,
			"cb_site_outgoingEmail" : opts.siteOutgoingEmail,
			"cb_site_mail_server"   : opts.mailServer,
			"cb_site_mail_username" : opts.mailUsername,
			"cb_site_mail_password" : opts.mailPassword,
			"cb_site_mail_smtp"     : opts.mailSmtp,
			"cb_site_mail_tls"      : opts.mailTls,
			"cb_site_mail_ssl"      : opts.mailSsl
		};

		variables.settingService.saveAll(
			settings.reduce( function( results, key, value ){
				arguments.results.append(
					variables.settingService.findByName( arguments.key ).setValue( arguments.value )
				);
				return arguments.results;
			}, [] )
		);
	}

}
