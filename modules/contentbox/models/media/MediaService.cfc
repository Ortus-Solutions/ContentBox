/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Manage's the system's media files
 */
component accessors="true" singleton {

	/**
	 * --------------------------------------------------------------------------
	 * DI
	 * --------------------------------------------------------------------------
	 */
	property name="log" inject="logbox:logger:{this}";
	property name="settingService" inject="settingservice@contentbox";
	property name="siteService" inject="provider:siteService@contentbox";

	/**
	 * --------------------------------------------------------------------------
	 * Properties
	 * --------------------------------------------------------------------------
	 */

	/**
	 * ContentBox Providers Map
	 */
	property name="providers" type="struct";

	/**
	 * --------------------------------------------------------------------------
	 * Static
	 * --------------------------------------------------------------------------
	 */

	// Static default media root, just in case it is not loaded.
	variables.DEFAULT_MEDIA_ROOT = "/contentbox-custom/_content";

	/**
	 * Constructor
	 *
	 * @wirebox.inject wirebox
	 */
	MediaService function init( required wirebox ){
		// The registered system media providers
		variables.providers = {};

		// store factory
		variables.wirebox = arguments.wirebox;

		// Register Core Media Providers
		registerProvider( arguments.wirebox.getInstance( "CFContentMediaProvider@contentbox" ) );
		registerProvider( arguments.wirebox.getInstance( "RelocationMediaProvider@contentbox" ) );
		registerProvider( arguments.wirebox.getInstance( "ForwardMediaProvider@contentbox" ) );

		return this;
	}

	/**
	 * Get the default system media provider name as a string
	 */
	function getDefaultProviderName(){
		return variables.settingService.getSetting( "cb_media_provider" );
	}

	/**
	 * Get the default system media provider object
	 *
	 * @return contentbox.models.media.BaseProvider
	 */
	function getDefaultProvider(){
		return getProvider( getDefaultProviderName() );
	}

	/**
	 * Get a named provider object
	 *
	 * @name The provider to get,that must be registered
	 *
	 * @return contentbox.models.media.BaseProvider
	 */
	function getProvider( required name ){
		return variables.providers[ arguments.name ];
	}

	/**
	 * Register a new media provider in ContentBox
	 *
	 * @provider The provider object to register
	 */
	MediaService function registerProvider( required contentbox.models.media.BaseProvider provider ){
		variables.providers[ arguments.provider.getName() ] = arguments.provider;
		return this;
	}

	/**
	 * UnRegister a provider in ContentBox
	 *
	 * @name The name of the provider to unregister
	 */
	MediaService function unRegisterProvider( required name ){
		structDelete( variables.providers, arguments.name );
		return this;
	}

	/**
	 * Get an array of registered providers in alphabetical order
	 */
	array function getRegisteredProviders(){
		return listToArray( listSort( structKeyList( variables.providers ), "textnocase" ) );
	}

	/**
	 * Get an array of registered provider names in alphabetical order with their display names
	 *
	 * @return array of structs { name, displayName, description }
	 */
	array function getRegisteredProvidersMap(){
		return getRegisteredProviders().map( function( thisProvider ){
			return {
				name        : arguments.thisProvider,
				displayName : variables.providers[ arguments.thisProvider ].getDisplayName(),
				description : variables.providers[ arguments.thisProvider ].getDescription()
			};
		} );
	}

	/**
	 * Get the path to the core media root
	 *
	 * @absolute Return the absolute path or relative, if absolute then it expands the path.
	 */
	function getCoreMediaRoot( required boolean absolute = false ){
		var mRoot = variables.settingService.getSetting( "cb_media_directoryRoot", variables.DEFAULT_MEDIA_ROOT );
		return ( arguments.absolute ? expandPath( mRoot ) : mRoot );
	}

	/**
	 * Verify a requested media path. Every public media request goes through it.
	 *
	 * @mediaPath The requested path, after URL decoding: "path" or "disk:path"
	 *
	 * @return The path to hand to the media provider, or an empty string if the request must be refused
	 */
	string function resolveMediaPath( required string mediaPath ) {
		var disk = "";
		var path = arguments.mediaPath;

		if ( find( ":", path ) ) {
			disk = listFirst( path, ":" );
			path = listRest( path, ":" );
			if ( !isMediaDisk( disk ) ) {
				return "";
			}
		}

		// No second colon or drive letter, backslashes, control characters or absolute paths.
		// A regex, because chr( 0 ) is an empty string on Lucee
		if (
			!len( path ) || find( ":", path ) || find( "\", path ) || reFind( "[[:cntrl:]]", path ) || left( path, 1 ) == "/"
		) {
			return "";
		}

		// No segment made only of dots and spaces, like ".." which some file systems also read from ".. "
		for ( var segment in listToArray( path, "/" ) ) {
			if ( reFind( "^[. ]+$", segment ) ) {
				return "";
			}
		}

		return arguments.mediaPath;
	}

	/**
	 * Is this a cbfs disk that public media URLs may read: the "contentbox" disk or the media disk of a site
	 *
	 * @disk The disk name
	 */
	boolean function isMediaDisk( required string disk ) {
		if ( arguments.disk == "contentbox" ) {
			return true;
		}

		for ( var site in variables.siteService.getAll() ) {
			if ( compareNoCase( site.getMediaDisk() ?: "", arguments.disk ) == 0 ) {
				return true;
			}
		}

		return false;
	}

}
