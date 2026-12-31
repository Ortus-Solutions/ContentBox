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
		event.paramValue( "filePath", "" ).paramValue( "fileName", "" );

		if ( find( "..", rc.filePath ) ) {
			return invalidImage( event );
		}

		prc.fileInfo = prc.activeDisk.info( rc.filePath );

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
			contents  = toBinary( listRest( rc.imgData, "," ) ),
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
	 * Get the contents of an image on the media disk, straight from the disk and not over HTTP
	 *
	 * @disk The media disk
	 * @path The path of the image in the disk
	 *
	 * @return The bytes, or null if the path leaves the disk, is missing or is not an image
	 */
	private any function getDiskImage( required any disk, required string path) {
		if ( find( "..", arguments.path ) || !arguments.disk.exists( arguments.path ) ) {
			return;
		}

		var contents = arguments.disk.getAsBinary( arguments.path );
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
		return isImageName && !find( "..", target ) ? target : "";
	}

	/**
	 * Reject a request that does not carry a usable image
	 */
	private function invalidImage( event ) {
		arguments.event.renderData( data = "Invalid image", statusCode = 400 );
	}

}
