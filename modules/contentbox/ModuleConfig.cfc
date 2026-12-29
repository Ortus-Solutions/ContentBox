/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * ContentBox Core module configuration
 */
component {

	/**
	 * The firewall rules that guard the admin. They live in code, so nobody can change them in the database,
	 * and they are placed ahead of every other rule, so no other rule can open up the admin.
	 * Finer permissions are declared with `secured` annotations on the handlers and actions.
	 */
	static {
		CORE_RULES = [
			{
				"secureList"  : "^contentbox-admin:",
				"whiteList"   : "^contentbox-admin:security\.",
				"permissions" : "CONTENTBOX_ADMIN",
				"redirect"    : "cbadmin/security/login"
			},
			{
				"secureList"  : "^contentbox-filebrowser:",
				"permissions" : "MEDIAMANAGER_ADMIN",
				"redirect"    : "cbadmin/security/login"
			}
		];
	}

	// Module Properties
	this.title = "ContentBox Core";
	this.author = "Ortus Solutions, Corp";
	this.webURL = "https://www.ortussolutions.com";
	this.version = "@version.number@+@build.number@";
	this.description = "This is the core module used to power the admin, RESTful and UI modules";
	this.viewParentLookup = true;
	this.layoutParentLookup = true;
	this.entryPoint = "cbcore";
	this.modelNamespace = "contentbox";
	this.cfmapping = "contentbox";
	// Load ContentBox Dependencies First.
	this.dependencies = [ "contentbox-deps"];

	/**
	 * Configure Module
	 */
	function configure() {
		// Verify custom module, this is needed for registration and loading.
		verifyCustomModule();

		// contentbox settings
		variables.settings = {
			// Code name
			"codename"    : "Psalm 144:1",
			"codenameLink": "https://www.bible.com/bible/114/psa.144.1.nkjv",
			// Officially supported languages for modules
			"languages"   : [ "de_DE", "en_US", "es_SV", "it_IT", "pt_BR"],
			// cbSecurity settings
			"cbSecurity"  : {
				// Load the security rules for ContentBox from our db model
				"firewall": {
					"rules": {
						"provider": {
							"source"    : "model",
							"properties": {
								"model" : "securityRuleService@contentbox",
								"method": "getSecurityRules"
							}
						}
					}
				}
			},
			// Array of mixins to inject into all content objects
			"contentHelpers": [],
			// Setting Overrides
			"settings"      : {
				// Global settings
				"global": {},
				// Site specific settings according to site slug
				"sites" : {}
			}
		};

		// i18n
		variables.cbi18n = { resourceBundles: { "cbcore": "#moduleMapping#/i18n/cbcore" } };

		// CB Module Conventions
		variables.conventions = { layoutsLocation: "themes", viewsLocation: "themes" };

		// Parent Affected Settings
		variables.parentSettings = {
			// File Browser module name override
			filebrowser_module_name: "contentbox-filebrowser"
		};

		// ContentBox Core Custom Events
		variables.interceptorSettings = {
			customInterceptionPoints: [ "cb_onContentRendering", "cb_onContentStoreRendering"]
		};

		// Async Executors for ContentBox Core
		// executors = { "contentbox-tasks" : { type : "scheduled", threads : 20 } };

		// interceptors
		variables.interceptors = [
			// Rate Limiter
			{
				class: "contentbox.models.security.RateLimiter",
				name : "RateLimiter@contentbox"
			},
			// CB RSS Cache Cleanup Ghost
			{
				class: "contentbox.models.rss.RSSCacheCleanup",
				name : "RSSCacheCleanup@contentbox"
			},
			// CB Content Cache Cleanup Ghost
			{
				class: "contentbox.models.content.util.ContentCacheCleanup",
				name : "ContentCacheCleanup@contentbox"
			},
			// Content Subscriptions
			{
				class: "contentbox.models.subscriptions.SubscriptionListener",
				name : "SubscriptionListener@contentbox"
			},
			// Content Renderers, remember order is important.
			{
				class: "contentbox.models.content.renderers.LinkRenderer",
				name : "LinkRenderer@contentbox"
			},
			{
				class: "contentbox.models.content.renderers.WidgetRenderer",
				name : "WidgetRenderer@contentbox"
			},
			{
				class: "contentbox.models.content.renderers.SettingRenderer",
				name : "SettingRenderer@contentbox"
			},
			{
				class: "contentbox.models.content.renderers.MarkdownRenderer",
				name : "MarkdownRenderer@contentbox"
			}
		];

		// Manual Mappings
		// binder.map( "customFieldService@contentbox" ).toDSL( "entityService:cbCustomField" );
		variables
			.binder
			.map( "SystemUtil@contentbox" )
			.to( "coldbox.system.core.util.Util" );
	}

	/**
	 * Development tier
	 */
	function development() {

	}

	/**
	 * Runs the ContentBox database migrations when the CONTENTBOX_AUTO_MIGRATE setting is true.
	 * It is off by default, so nothing changes for existing installs unless you opt in.
	 * It runs before ContentBox reads its settings, so it can build the schema of an empty database
	 * on first start (Docker, Express, WAR) with no CLI involved.
	 *
	 * Settings (environment variable or Java system property):
	 * - CONTENTBOX_AUTO_MIGRATE : true to run the migrations on startup, default false
	 * - DB_GRAMMAR              : The qb grammar, default AutoDiscover@qb, or the lowercase PostgreSQL grammar on PostgreSQL
	 * - DB_SCHEMA               : Optional database schema
	 */
	private function autoMigrate(){
		if ( !isBoolean( getSystemSetting( "CONTENTBOX_AUTO_MIGRATE", false ) ) || !getSystemSetting( "CONTENTBOX_AUTO_MIGRATE", false ) ) {
			return;
		}

		var migrationService = wirebox.getInstance(
			name          = "MigrationService@cfmigrations",
			initArguments = {
				manager             : "cfmigrations.models.QBMigrationManager",
				migrationsDirectory : "/contentbox/migrations",
				seedsDirectory      : "/contentbox/migrations/seeds",
				properties          : {
					defaultGrammar  : resolveMigrationGrammar(),
					datasource      : "contentbox",
					schema          : getSystemSetting( "DB_SCHEMA", "" ),
					migrationsTable : "cfmigrations"
				}
			}
		);

		migrationService.install();
		if ( migrationService.hasMigrationsToRun( "up" ) ) {
			log.info( "CONTENTBOX_AUTO_MIGRATE is on, running the ContentBox migrations" );
			migrationService.runAllMigrations( "up" );
		}
	}

	/**
	 * The qb grammar of the app migrations: DB_GRAMMAR when it is set, the lowercase grammar on PostgreSQL
	 * (see PostgresLowercaseGrammar), an Oracle grammar that skips ON DELETE NO ACTION, and the one qb discovers from the datasource on any other database.
	 * TEMPORARY: the PostgreSQL branch goes away when qb ships the lowercase grammar, the Oracle one when qb fixes
	 * its foreign keys (see OracleNoActionGrammar).
	 */
	private string function resolveMigrationGrammar(){
		var configured = getSystemSetting( "DB_GRAMMAR", "" );
		if ( len( configured ) ) {
			return configured;
		}
		cfdbinfo( type = "version", name = "local.dbInfo", datasource = "contentbox" );
		switch ( dbInfo.DATABASE_PRODUCTNAME ) {
			case "PostgreSQL":
				return "PostgresLowercaseGrammar@contentbox";
			case "Oracle":
				return "OracleNoActionGrammar@contentbox";
			default:
				return "AutoDiscover@qb";
		}
	}

	/**
	 * Fired when the module is registered and activated.
	 */
	function onLoad() {
		// Create `cb` alias : REMOVE BY CONTENTBOX NEXT MAJOR VERSION
		binder.mapDirectory( packagePath = "contentbox.models", namespace = "@cb" );
		// Optional: bring the database schema up to date BEFORE we read any settings
		autoMigrate();
		var settingService = wirebox.getInstance( "settingService@contentbox" );
		// Pre-flight check settings
		settingService.preFlightCheck();
		// Loadup Config Overrides
		settingService.loadConfigOverrides();
		// Load Environment Overrides Now, they take precedence
		settingService.loadEnvironmentOverrides();

		var diskService = wirebox.getInstance( "DiskService@cbfs" );

		if ( !diskService.has( "contentbox" ) ) {
			diskService.register(
					"contentbox",
					"Local",
					{
						path   : expandPath( settingService.getSetting( "cb_media_directoryRoot" ) ),
						diskUrl: function() {
							return variables
								.wirebox
								.getInstance( "CBHelper@contentBox" )
								.site()
								.getSiteRoot() & "/modules_app/contentbox-custom/_content";
						}
					}
				);
		}

		// Startup the ContentBox modules, if any
		wirebox.getInstance( "moduleService@contentbox" ).startup();
	}

	/**
	 * Fired when the module is unregistered and unloaded
	 */
	function onUnload() {

	}

	/************************************** APP LISTENERS *********************************************/

	/**
	 * Listen to when application and all modules are fully loaded.
	 * We use this interception to startup some services and discoveries.
	 */
	function afterConfigurationLoad( event, data, rc, prc ) {
		// Discover all widgets
		wirebox.getInstance( "widgetservice@contentbox" ).getWidgets();
		// Set ContentBox up from the CONTENTBOX_ADMIN_* environment variables, if they are present
		autoSetup();
	}

	/**
	 * cbsecurity has loaded the module and database rules by now, so put the core rules ahead of them
	 */
	function afterAspectsLoad( event, data, rc, prc ) {
		// A copy, so normalizing never changes the static
		var rules = wirebox
			.getInstance( "rulesLoader@cbSecurity" )
			.normalizeRules( rules = duplicate( static.CORE_RULES ), module = "contentbox" );
		var firewall = controller
			.getInterceptorService()
			.getInterceptor( "cbsecurity@global" )
			.getProperties().firewall.rules.inline;

		// Backwards, so they end up first and in the order they are declared
		for ( var i = rules.len(); i >= 1; i-- ) {
			firewall.prepend( rules[ i ] );
		}
	}

	/************************************** PRIVATE *********************************************/

	/**
	 * Sets up ContentBox (admin, default site, settings) from the CONTENTBOX_ADMIN_*
	 * environment variables when ContentBox is not set up yet. Does nothing when it is already set up
	 * or when the required variables are missing. Used by Docker, Express and WAR installs.
	 * The database must have its schema already, see CONTENTBOX_AUTO_MIGRATE.
	 */
	private function autoSetup(){
		var setupService = wirebox.getInstance( "SetupService@contentbox" );
		if ( setupService.isSetup() || !setupService.hasEnvironmentOptions() ) {
			return;
		}
		log.info( "ContentBox is not set up and the CONTENTBOX_ADMIN_* variables are present, running setup" );
		setupService.setup( setupService.getOptionsFromEnvironment() );
	}

	/**
	 * Verify the custom module exists. If not, we will auto-generate one to avoid conflicts
	 * and issues with new custom approaches.
	 */
	private function verifyCustomModule() {
		var appPath = controller.getSetting( "ApplicationPath" );
		var customModulesPath = appPath & "modules_app/contentbox-custom";

		// Verify modules_app: just in case
		if ( !directoryExists( appPath & "modules_app" ) ) {
			directoryCreate( appPath & "modules_app" );
		}

		// Build out the module
		if ( !directoryExists( customModulesPath ) ) {
			directoryCreate( customModulesPath );
			directoryCreate( customModulesPath & "/_content" );
			directoryCreate( customModulesPath & "/_modules" );
			directoryCreate( customModulesPath & "/_themes" );
			directoryCreate( customModulesPath & "/_widgets" );
			fileCopy(
				modulePath & "/models/modules/custom/ModuleConfigBase.cfc",
				customModulesPath & "/ModuleConfig.cfc"
			);
		}
	}

}