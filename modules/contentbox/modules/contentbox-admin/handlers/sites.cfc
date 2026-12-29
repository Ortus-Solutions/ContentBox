/**
 * Manage ContentBox Sites
 */
component extends="baseHandler" {
	// Dependencies
	property name="siteService" inject="siteService@contentbox";

	property name="themeService" inject="themeService@contentbox";

	property name="pageService" inject="pageService@contentbox";

	/**
	 * Pre handler
	 */
	function preHandler(
		event,
		action,
		eventArguments,
		rc,
		prc
	) {
		// Tab control
		prc.tabSystem = true;
	}

	/**
	 * Show sites
	 */
	function index( event, rc, prc ) secured="SITES_ADMIN" {
		// Exit Handler
		prc.xehSiteRemove = "#prc.cbAdminEntryPoint#.sites.remove";
		prc.xehSiteEditor = "#prc.cbAdminEntryPoint#.sites.editor";
		prc.xehExportAll = "#prc.cbAdminEntryPoint#.sites.exportAll";
		prc.xehExport = "#prc.cbAdminEntryPoint#.sites.export";
		prc.xehImportAll = "#prc.cbAdminEntryPoint#.sites.importAll";

		// get content pieces
		prc.sites = variables.siteService.getAll( sortOrder = "name asc" );

		// tab
		prc.tabSystem_sites = true;

		// view
		event.setView( "sites/index" );
	}

	/**
	 * Site Editor
	 */
	function editor( event, rc, prc ) secured="SITES_ADMIN" {
		// tab
		prc.tabSystem_sites = true;
		// get new or persisted
		if ( isNull( prc.site ) ) {
			prc.site = variables.siteService.get( event.getValue( "siteID", 0 ) );
		}
		// Get all registered themes
		prc.themes = variables.themeService.getThemes();
		// pages
		prc.pages = variables.pageService.search(
				sortOrder    = "slug asc",
				isPublished  = true,
				siteID       = prc.site.getsiteID(),
				propertyList = "contentID,slug,title"
			).pages;

		prc.registeredDisks = cbfs()
			.getDisks()
			.keyArray()
			.filter( ( name ) => name != "default" && name != "temp" );

		// exit handlers
		prc.xehSiteSave = "#prc.cbAdminEntryPoint#.sites.save";

		// view
		event.setView( "sites/editor" );
	}

	/**
	 * Save a Site
	 */
	function save( event, rc, prc ) secured="SITES_ADMIN" {
		// populate and get content
		prc.site = populate( model = variables.siteService.get( rc.siteID ), exclude = "siteID" );
		// validate it
		var vResults = validate( prc.site );
		if ( !vResults.hasErrors() ) {
			// announce event
			announce(
				"cbadmin_preSiteSave",
				{ site: prc.site, siteID: rc.siteID }
			);
			// save rule
			variables.siteService.save( prc.site );
			// announce event
			announce( "cbadmin_postSiteSave", { site: prc.site } );
			// Message
			cbMessageBox().info( "Site saved!" );
			relocate( prc.xehSitesManager );
		} else {
			cbMessageBox().warn( vResults.getAllErrors() );
			return editor( argumentCollection = arguments );
		}
	}

	/**
	 * Remove a site
	 */
	function remove( event, rc, prc ) secured="SITES_ADMIN" {
		// Get requested site to remove
		var oSite = variables.siteService.get( rc.siteID );
		// announce event
		announce( "cbadmin_preSiteRemove", { site: oSite } );
		// Now delete it
		variables.siteService.delete( oSite );
		// announce event
		announce( "cbadmin_postSiteRemove", { siteID: rc.siteID } );
		// Message
		cbMessageBox().setMessage( "info", "Site Removed!" );
		// relocate
		relocate( prc.xehSitesManager );
	}

	/**
	 * Change current editing site
	 */
	function changeSite( event, rc, prc ) {
		variables.siteService.setCurrentWorkingsiteID( rc.siteID );
		relocate( prc.xehDashboard );
	}

	/**
	 * Export a site
	 */
	function export( event, rc, prc ) secured="TOOLS_EXPORT"{
		// Set a high timeout for long exports
		setting requestTimeout="9999";
		return variables
			.siteService
			.get( event.getValue( "siteID", 0 ) )
			.getMemento( profile = "export" );
	}

	/**
	 * Export all sites
	 */
	function exportAll( event, rc, prc ) secured="TOOLS_EXPORT"{
		// Set a high timeout for long exports
		setting requestTimeout="9999";
		return variables.siteService.getAllForExport();
	}

	/**
	 * Import sites
	 */
	function importAll( event, rc, prc ) secured="TOOLS_IMPORT"{
		event.paramValue( "importFile", "" );
		event.paramValue( "overrideContent", false );
		try {
			if ( len( rc.importFile ) && fileExists( rc.importFile ) ) {
				var importLog = variables.siteService.importFromFile( importFile = rc.importFile,
						override = rc.overrideContent );
				cbMessageBox().info( "Site(s) imported sucessfully!" );
				flash.put( "importLog", importLog );
			} else {
				cbMessageBox().error(
						"The import file is invalid: #rc.importFile# cannot continue with import"
					);
			}
		} catch (any e) {
			rethrow;
			var errorMessage = "Error importing file: #e.message# #e.detail# #e.stackTrace#";
			log.error( errorMessage, e );
			cbMessageBox().error( errorMessage );
		}
		relocate( prc.xehSitesManager );
	}

}