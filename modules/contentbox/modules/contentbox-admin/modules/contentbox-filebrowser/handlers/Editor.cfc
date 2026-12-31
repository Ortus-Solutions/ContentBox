/**
 * Image Editor
 */
component extends="coldbox.system.EventHandler" secured="MEDIAMANAGER_ADMIN" {
	property name="cb" inject="CBHelper@contentbox";

	/**
	 * Pre handler
	 */
	function preHandler( event, currentAction, rc, prc ) {
		prc.activeDisk = cbfs().get(
				variables
						.cb
						.site()
						.getMediaDisk() ?:
					"contentbox"
			);
	}

	/**
	 * Index
	 */
	any function index( event, rc, prc ) {
		event.paramValue( "imagePath", "" ).paramValue( "imageName", "" );

		var thisImage = imageRead( prc.activeDisk.url( rc.imagepath ) );
		var info = imageInfo( thisImage );
		prc.width = info.width;
		prc.height = info.height;
		// The media route delivers files from the media disks
		prc.imageSrc = event.buildLink( "__media/" ) & prc.activeDisk.getName() & ":" & listToArray( rc.imagePath, "/" )
			.map( ( segment ) => urlEncodedFormat( segment ) )
			.toList( "/" );
		prc.fileType = listLast( rc.imageName, "." );

		if ( event.isAjax() ) {
			event.renderData( data = view( view = "editor/index", layout = "ajax" ) );
		} else {
			event.setView( view = "editor/index", layout = "ajax" );
		}
	}

	/**
	 * Info
	 */
	any function info( event, rc, prc ) {
		event
			.paramValue( "filePath", "" )
			.paramValue( "fileSrc", "" )
			.paramValue( "fileName", "" );

		if ( !isImageFile( prc.activeDisk.url( rc.filePath ) ) ) {
			prc.fileInfo = prc.activeDisk.info( rc.filePath );
		} else {
			prc.fileInfo = prc.activeDisk.info( rc.filePath );
			prc.imgInfo = imageInfo( imageRead( prc.activeDisk.url( rc.filePath ) ) );
			prc.fileRelPath = rc.fileSrc;
			prc.fileSrc = event.buildLink( "" ) & rc.fileSrc;
		}

		if ( event.isAjax() ) {
			event.renderData( data = view( view = "editor/info", layout = "ajax" ) );
		} else {
			event.setView( view = "editor/info", layout = "ajax" );
		}
	}

	/**
	 * Crop image
	 */
	any function crop( event, rc, prc ) {
		// params
		event
			.paramValue( "imgX", "" )
			.paramValue( "imgY", "" )
			.paramValue( "width", "" )
			.paramValue( "height", "" )
			.paramValue( "imgData", "" );

		if ( !isImageData( rc.imgData ) ) {
			return invalidImage( event );
		}

		var sourceImage = imageReadBase64( rc.imgData );

		// crop the image using the supplied coords from the url request
		imageCrop(
			sourceImage,
			rc.imgX,
			rc.imgY,
			rc.width,
			rc.height
		);

		cfimage( action = "writeToBrowser", source = sourceImage );

		event.noRender();
	}

	/**
	 * Scale image
	 */
	any function imageScale( event, rc, prc ) {
		// params
		event
			.paramValue( "width", "" )
			.paramValue( "height", "" )
			.paramValue( "imgData", "" );

		if ( !isImageData( rc.imgData ) ) {
			return invalidImage( event );
		}

		var sourceImage = imageReadBase64( rc.imgData );

		imageResize(
			sourceImage,
			rc.width,
			rc.height
		);

		cfimage( action = "writeToBrowser", source = sourceImage );

		event.noRender();
	}

	/**
	 * Flip/rotate image
	 */
	any function imageTransform( event, rc, prc ) {
		// params
		event.paramValue( "imgData", "" ).paramValue( "val", "" );

		if ( !isImageData( rc.imgData ) ) {
			return invalidImage( event );
		}

		var sourceImage = imageReadBase64( rc.imgData );
		imageSetAntialiasing( sourceImage, true );

		// flip or rotate the image
		imageFlip( sourceImage, rc.val );

		cfimage( action = "writeToBrowser", source = sourceImage );

		event.noRender();
	}

	/**
	 * Save image
	 */
	any function imageSave( event, rc, prc ) {
		// params
		event
			.paramValue( "imgData", "" )
			.paramValue( "imgPath", "" )
			.paramValue( "imgName", "" )
			.paramValue( "saveAs", "" )
			.paramValue( "overwrite", false );

		if ( !isImageData( rc.imgData ) ) {
			return invalidImage( event );
		}

		var target = getSaveTarget( rc.imgPath, rc.imgName, rc.saveAs, rc.overwrite );
		if ( !len( target ) ) {
			return invalidImage( event );
		}

		prc.activeDisk.create(
			path      = target,
			contents  = toBinary( listRest( rc.imgData, "," ) ),
			overwrite = rc.overwrite
		);

		event.noRender();
	}

	/**
	 * Is this a base64 data URI that really holds a png, jpg or gif image?
	 * The editor only works with data sent by the browser, so it never fetches URLs or reads server files.
	 *
	 * @data The data URI
	 */
	private boolean function isImageData( required string data ) {
		if ( !reFindNoCase( "^data:image/(png|jpe?g|gif);base64,", arguments.data ) ) {
			return false;
		}
		try {
			var stream = createObject( "java", "java.io.ByteArrayInputStream" ).init(
				toBinary( listRest( arguments.data, "," ) )
			);
			var image = createObject( "java", "javax.imageio.ImageIO" ).read( stream );
			return !isNull( image );
		} catch ( any e ) {
			return false;
		}
	}

	/**
	 * Get the media disk path to save an edited image to
	 *
	 * @imgPath   The path of the image being edited
	 * @imgName   The name of the image being edited
	 * @saveAs    An optional new name
	 * @overwrite Overwrite the edited image
	 *
	 * @return The path, or an empty string if it is not an allowed image path
	 */
	private string function getSaveTarget(
		required string imgPath,
		required string imgName,
		required string saveAs,
		required boolean overwrite
	) {
		var target = arguments.saveAs;

		if ( !len( target ) ) {
			target = arguments.overwrite ? arguments.imgPath : getDirectoryFromPath( arguments.imgPath ) & "_edited_" & arguments.imgName;
		} else if ( !find( ".", listLast( target, "/\" ) ) ) {
			target &= "." & listLast( arguments.imgPath, "." );
		}

		var isImageName = reFindNoCase( "\.(png|jpe?g|gif)$", target ) > 0;
		return isImageName && !find( "..", target ) ? target : "";
	}

	/**
	 * Reject a request that does not carry a usable image
	 */
	private function invalidImage( event ) {
		arguments.event.renderData( data = "Invalid image", statusCode = 400 );
	}

}
