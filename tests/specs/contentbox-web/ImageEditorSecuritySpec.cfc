/**
 * The image editor only accepts image data from the browser. It never fetches URLs or reads server files.
 */
component extends="tests.resources.BaseApiTest" {

	variables.PNG = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==";

	function run(){
		describe( "Image editor", function(){
			beforeEach( function( currentSpec ){
				setup();
				loginUser();
				disk = getInstance( "DiskService@cbfs" ).get( "contentbox" );
				cleanup();
			} );

			afterEach( function( currentSpec ){
				cleanup();
			} );

			it( "saves image data sent by the browser", function(){
				save( "data:image/png;base64," & variables.PNG, "zz_editor_new.png" );
				expect( disk.exists( "zz_editor_new.png" ) ).toBeTrue();
			} );

			it( "adds the original extension to a new name without one", function(){
				save( "data:image/png;base64," & variables.PNG, "zz_editor_noext" );
				expect( disk.exists( "zz_editor_noext.png" ) ).toBeTrue();
			} );

			it( "does not read a server file", function(){
				save( "/no-such-http/../box.json", "zz_editor_file.png" );
				expect( disk.exists( "zz_editor_file.png" ) ).toBeFalse();
			} );

			it( "does not fetch a URL", function(){
				save( "http://127.0.0.1:8589/index.cfm", "zz_editor_url.png" );
				expect( disk.exists( "zz_editor_url.png" ) ).toBeFalse();
			} );

			it( "rejects data that is not an image", function(){
				save( "data:image/png;base64," & toBase64( "not an image" ), "zz_editor_text.png" );
				expect( disk.exists( "zz_editor_text.png" ) ).toBeFalse();
			} );

			it( "rejects a name without an image extension", function(){
				save( "data:image/png;base64," & variables.PNG, "zz_editor_script.cfm" );
				expect( disk.exists( "zz_editor_script.cfm" ) ).toBeFalse();
				expect( disk.exists( "zz_editor_script.cfm.png" ) ).toBeFalse();
			} );

			it( "rejects a name that leaves the folder", function(){
				save( "data:image/png;base64," & variables.PNG, "../zz_editor_up.png" );
				expect( fileExists( expandPath( "/root/modules_app/contentbox-custom/zz_editor_up.png" ) ) ).toBeFalse();
			} );

			it( "keeps paths inside the media disk", function(){
				var disk    = getInstance( "DiskService@cbfs" ).get( "contentbox" );
				var sibling = disk.buildDiskPath( "" ).reReplace( "[/\\]+$", "" ) & "-private";
				directoryCreate( sibling, true, true );
				fileWrite( sibling & "/secret.png", toBinary( variables.PNG ) );

				try {
					for ( var action in [ "index", "info" ] ) {
						setup();
						loginUser();
						var event = post(
							route  = "cbFileBrowser/editor/" & action,
							params = { imagePath : sibling & "/secret.png", filePath : sibling & "/secret.png" }
						);
						expect( event.getRenderData().statusCode ).toBe( 400 );
					}

					setup();
					loginUser();
					post(
						route  = "cbFileBrowser/editor/imageSave",
						params = { imgData : "data:image/png;base64," & variables.PNG, saveAs : sibling & "/written.png" }
					);
					expect( fileExists( sibling & "/written.png" ) ).toBeFalse();
				} finally {
					directoryDelete( sibling, true );
					var junk = disk.buildDiskPath( listFirst( sibling.replace( "\", "/", "all" ), "/" ) );
					if ( directoryExists( junk ) ) {
						directoryDelete( junk, true );
					}
				}
			} );

			it( "saves in the format of the new extension", function(){
				var disk = getInstance( "DiskService@cbfs" ).get( "contentbox" );
				for ( var expected in [ { name : "zz-format.jpg", magic : "FFD8" }, { name : "zz-format.gif", magic : "4749" } ] ) {
					setup();
					loginUser();
					post(
						route  = "cbFileBrowser/editor/imageSave",
						params = { imgData : "data:image/png;base64," & variables.PNG, saveAs : expected.name }
					);
					var written = binaryEncode( disk.getAsBinary( expected.name ), "hex" );
					disk.delete( expected.name );
					expect( left( written, 4 ) ).toBe( expected.magic );
				}
			} );

			it( "keeps transparency in a GIF and puts a JPEG on white", function(){
				var disk        = getInstance( "DiskService@cbfs" ).get( "contentbox" );
				var transparent = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAC0lEQVR4nGNgQAcAABIAAXfx+gAAAAAASUVORK5CYII=";
				var pixels      = {};
				for ( var name in [ "zz-alpha.gif", "zz-alpha.jpg" ] ) {
					setup();
					loginUser();
					post( route = "cbFileBrowser/editor/imageSave", params = { imgData : transparent, saveAs : name } );
					var saved = imageReadBase64( toBase64( disk.getAsBinary( name ) ) );
					pixels[ name ] = imageGetBufferedImage( saved ).getRGB( 0, 0 );
					disk.delete( name );
				}
				// An ARGB value is negative when opaque
				expect( pixels[ "zz-alpha.gif" ] ).toBeGTE( 0 );
				expect( pixels[ "zz-alpha.jpg" ] ).toBe( -1 );
			} );

			it( "rejects an SVG sent as a PNG", function(){
				var svg   = '<svg xmlns="http://www.w3.org/2000/svg" width="2" height="2"></svg>';
				var event = post(
					route  = "cbFileBrowser/editor/imageSave",
					params = { imgData : "data:image/png;base64," & toBase64( svg ), saveAs : "zz-svg.png" }
				);
				expect( event.getRenderData().statusCode ).toBe( 400 );
			} );

			it( "does not open images outside the media disk", function(){
				for ( var action in [ "index", "info" ] ) {
					setup();
					loginUser();
					var event = post(
						route  = "cbFileBrowser/editor/" & action,
						params = { imagePath : "../ContentBoxIcon300.png", filePath : "../ContentBoxIcon300.png" }
					);
					expect( event.getRenderData().statusCode ).toBe( 400 );
				}
			} );

			for ( var action in [ "crop", "imageScale", "imageTransform" ] ) {
				it(
					title = "does not fetch a URL in #action#",
					data  = { action : action },
					body  = function( data ){
						var event = post(
							route  = "cbFileBrowser/editor/" & data.action,
							params = {
								imgData : "http://127.0.0.1:8589/index.cfm",
								imgPath : "http://127.0.0.1:8589/index.cfm",
								width : 1, height : 1, imgX : 0, imgY : 0, val : "90"
							}
						);
						expect( event.getRenderData().statusCode ).toBe( 400 );
					}
				);
			}
		} );
	}

	private function save( required imgData, required saveAs ){
		return post(
			route  = "cbFileBrowser/editor/imageSave",
			params = { imgData : arguments.imgData, imgLoc : arguments.imgData, imgPath : "x.png", imgName : "x.png", saveAs : arguments.saveAs }
		);
	}

	private function cleanup(){
		for ( var name in [ "zz_editor_new.png", "zz_editor_noext.png", "zz_editor_file.png", "zz_editor_url.png", "zz_editor_text.png", "zz_editor_script.cfm" ] ) {
			if ( disk.exists( name ) ) {
				disk.delete( name );
			}
		}
	}

}
