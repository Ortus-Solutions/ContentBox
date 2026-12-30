/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Handles media services
 */
component singleton {
	// DI
	property name="mediaService" inject="id:mediaService@contentbox";

	property name="settingService" inject="id:settingService@contentbox";

	/**
	 * Deliver Media
	 */
	function index( event, rc, prc ) {
		// Set to render so there is no attempt to find a view
		event.noRender();
		// Param cache purge
		event.paramValue( "cbcache", "false" );
		if ( !isBoolean( rc.cbcache ) ) {
			rc.cbcache = false;
		}

		// Get the requested media path
		var replacePath = ( len( prc.cbEntryPoint ) ? "#prc.cbEntryPoint#/" : "" ) & event.getCurrentRoute();

		prc.mediaPath = reReplace(
			trim(
				replaceNoCase(
					urlDecode( event.getCurrentRoutedURL() ),
					replacePath,
					""
				)
			),
			"\/$",
			""
		);

		// Determine if ColdBox is doing a format extension detection?
		if ( structKeyExists( rc, "format" ) && len( rc.format ) ) {
			prc.mediaPath &= ".#rc.format#";
		}

		// Never read outside the media root, whatever was requested
		var requestedPath = prc.mediaPath;
		prc.mediaPath     = mediaService.resolveMediaPath( requestedPath );

		// Get the media provider
		var mediaProvider = mediaService.getDefaultProvider();
		// Check if media path detected
		if ( !len( prc.mediaPath ) || !mediaProvider.mediaExists( prc.mediaPath ) ) {
			// return invalid media
			return invalidMedia(
				event,
				rc,
				prc
			);
		}

		// Announce media delivery
		var iData = { mediaPath: prc.mediaPath, mediaProvider: mediaProvider };
		announce( "cbui_onMediaRequest", iData );

		// Media Caching Headers
		if ( !rc.cbcache && settingService.getSetting( "cb_media_provider_caching" ) ) {
			// Set expiration for one year in advanced
			event
				.setHTTPHeader(
					name  = "expires",
					value = "#getHTTPTimeString( dateAdd(
							"yyyy",
							1,
							now()
						) )#"
				)
				.setHTTPHeader( name = "pragma", value = "cache" )
				.setHTTPHeader( name = "cache-control", value = "public, max-age=2592000" );
		} else {
			event
				.setHTTPHeader( name = "expires", value = "#getHTTPTimeString( now() )#" )
				.setHTTPHeader( name = "pragma", value = "no-cache" )
				.setHTTPHeader(
					name  = "cache-control",
					value = "no-cache, no-store, must-revalidate"
				);
		}

		// Deliver it baby!
		mediaProvider.deliverMedia( prc.mediaPath );
	}

	/************************************** PRIVATE *********************************************/

	// Invalid Media
	private function invalidMedia( event, rc, prc ) {
		// Announce invalid media
		var iData = { mediaPath: prc.mediaPath };
		announce( "cbui_onInvalidMediaRequest", iData );
		// Render invalid media. The action turned rendering off, so turn it back on or the 404 is never sent
		event.noRender( remove = true );
		event.renderData(
				data       = "<h1>404: Requested path not found</h1>",
				statusCode = "404"
			);
	}

}