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

		var contents = getDiskImage( prc.activeDisk, rc.imagePath );
		if ( isNull( contents ) ) {
			return invalidImage( event );
		}

		var info   = imageInfo( imageReadBase64( toBase64( contents ) ) );
		prc.width  = info.width;
		prc.height = info.height;
		// The public address of the image: the media route of the site's entry point
		var entryPoint = getSetting( "modules" )[ "contentbox-ui" ].entryPoint;
		var segments   = listToArray( getDiskPath( rc.imagePath ), "/" ).map( ( segment ) => urlEncodedFormat( segment ) );
		prc.imageSrc   = event.buildLink( arrayToList( listToArray( entryPoint & "/__media", "/" ), "/" ) & "/" ) &
		prc.activeDisk.getName() & ":" & arrayToList( segments, "/" );

		// The preview is inline: a media disk on another origin would block the browser from editing it
		var extension    = lCase( listLast( rc.imagePath, "." ) );
		var type         = extension == "jpg" ? "jpeg" : extension;
		prc.imagePreview = "data:image/#type#;base64,#toBase64( contents )#";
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
		event.paramValue( "filePath", "" ).paramValue( "fileName", "" );

		var filePath = getDiskPath( rc.filePath );
		if ( !len( filePath ) || !prc.activeDisk.exists( filePath ) ) {
			return invalidImage( event );
		}

		prc.fileInfo = prc.activeDisk.info( filePath );

		var contents = getDiskImage( prc.activeDisk, rc.filePath );
		if ( !isNull( contents ) ) {
			prc.imgInfo = imageInfo( imageReadBase64( toBase64( contents ) ) );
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

		renderImage( event, sourceImage, rc.imgData );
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

		renderImage( event, sourceImage, rc.imgData );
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

		renderImage( event, sourceImage, rc.imgData );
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
			contents  = toImageFormat( rc.imgData, listLast( target, "." ) ),
			overwrite = rc.overwrite
		);

		event.noRender();
	}

	/**
	 * Send the edited image back inline, so no temporary file or engine image servlet is needed
	 *
	 * @image  The edited image
	 * @source The data URI the image came from
	 */
	private function renderImage( event, required any image, required string source) {
		var bufferedImage = imageGetBufferedImage( arguments.image );
		var imageIO       = createObject( "java", "javax.imageio.ImageIO" );
		var output        = createObject( "java", "java.io.ByteArrayOutputStream" ).init();
		var type          = reFindNoCase( "^data:image/jpe?g", arguments.source ) ? "jpeg" : "png";

		// The JPEG writer refuses images with transparency, so those are sent as PNG
		if ( !imageIO.write( bufferedImage, type, output ) ) {
			type = "png";
			imageIO.write( bufferedImage, type, output );
		}

		arguments.event.renderData(
			type = "html",
			data = '<img src="data:image/#type#;base64,#toBase64( output.toByteArray() )#" />'
		);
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
			return isImageContent( toBinary( listRest( arguments.data, "," ) ) );
		} catch ( any e ) {
			return false;
		}
	}

	/**
	 * Can these bytes be read as an image?
	 *
	 * @contents The file contents
	 */
	private boolean function isImageContent( required any contents) {
		try {
			var stream = createObject( "java", "java.io.ByteArrayInputStream" ).init( arguments.contents );
			var image  = createObject( "java", "javax.imageio.ImageIO" ).read( stream );
			return !isNull( image );
		} catch ( any e ) {
			return false;
		}
	}

	/**
	 * Get the bytes of a data URI in the format of the extension it is saved with
	 *
	 * @data      The data URI
	 * @extension png, jpg, jpeg or gif
	 */
	private any function toImageFormat( required string data, required string extension) {
		var format = lCase( arguments.extension ) == "jpg" ? "jpeg" : lCase( arguments.extension );
		if ( reFindNoCase( "^data:image/" & format & ";", arguments.data ) ) {
			return toBinary( listRest( arguments.data, "," ) );
		}

		var image = imageReadBase64( arguments.data );
		// JPEG has no transparency and Adobe's GIF writer fails on it, so both are put on white
		if ( format == "jpeg" || format == "gif" ) {
			var canvas = imageNew( "", imageGetWidth( image ), imageGetHeight( image ), "rgb", "white" );
			imagePaste( canvas, image, 0, 0 );
			image = canvas;
		}

		var output = createObject( "java", "java.io.ByteArrayOutputStream" ).init();
		createObject( "java", "javax.imageio.ImageIO" ).write( imageGetBufferedImage( image ), format, output );
		return output.toByteArray();
	}

	/**
	 * Keep a path from the browser inside the media disk
	 *
	 * @path The path sent by the browser, which may start with a slash
	 *
	 * @return The path relative to the disk, or an empty string if it is not allowed
	 */
	private string function getDiskPath( required string path) {
		var diskPath = reReplace( replace( arguments.path, "\", "/", "all" ), "^/+", "" );
		return find( "..", diskPath ) || reFind( "^[a-zA-Z]:", diskPath ) ? "" : diskPath;
	}

	/**
	 * Get the contents of an image on the media disk, straight from the disk and not over HTTP
	 *
	 * @disk The media disk
	 * @path The path of the image in the disk
	 *
	 * @return The bytes, or null if the path leaves the disk, is missing or is not an image
	 */
	private any function getDiskImage( required any disk, required string path) {
		var diskPath = getDiskPath( arguments.path );
		if ( !len( diskPath ) || !arguments.disk.exists( diskPath ) ) {
			return;
		}

		var contents = arguments.disk.getAsBinary( diskPath );
		if ( isImageContent( contents ) ) {
			return contents;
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
		return isImageName ? getDiskPath( target ) : "";
	}

	/**
	 * Reject a request that does not carry a usable image
	 */
	private function invalidImage( event ) {
		arguments.event.renderData( data = "Invalid image", statusCode = 400 );
	}

}
