/**
 * Public media requests may only read files inside the media root
 */
component extends="tests.resources.BaseTest" {

	function beforeAll() {
		super.beforeAll();
		setup();
		variables.mediaService = getInstance( "mediaService@contentbox" );
		var mediaRoot          = variables.mediaService.getCoreMediaRoot( absolute = true );
		// A file next to the media root, which no media request may reach
		variables.canary = getDirectoryFromPath( mediaRoot ) & "media-path-canary.txt";
		fileWrite( variables.canary, "outside" );
	}

	function afterAll() {
		fileDelete( variables.canary );
		super.afterAll();
	}

	function run( testResults, testBox ) {
		describe(
			"Media paths",
			() => {
				beforeEach(
					() => {
						setup();
						// Rolled back sites must not linger in the cache
						getInstance( "siteService@contentbox" ).clearMediaDisks();
					}
				);

				afterEach(
					() => {
						getInstance( "siteService@contentbox" ).clearMediaDisks();
					}
				);

				it(
					"caches the media disks until a site is saved or deleted",
					() => {
						withRollback(
							() => {
								var siteService = getInstance( "siteService@contentbox" );
								expect( mediaService.isMediaDisk( "temp" ) ).toBeFalse();

								var site = siteService.new( {
									name        : "Media Disk Test",
									slug        : "media-disk-test",
									domain      : "mediadisk.test",
									domainRegex : "mediadisk\.test",
									homepage    : "cbBlog",
									activeTheme : "default",
									mediaDisk   : "temp"
								} );
								siteService.save( site );
								ormFlush();
								expect( mediaService.isMediaDisk( "temp" ) ).toBeTrue( "Saving did not clear the cache" );

								siteService.delete( site );
								ormFlush();
								expect( mediaService.isMediaDisk( "temp" ) ).toBeFalse( "Deleting did not clear the cache" );
							}
						);
					}
				);

				it(
					"keeps paths inside the media root",
					() => {
						expect( mediaService.resolveMediaPath( "logo.png" ) ).toBe( "logo.png" );
						expect( mediaService.resolveMediaPath( "sites/default/my photo.v2..final.png" ) ).toBe(
							"sites/default/my photo.v2..final.png"
						);
						expect( mediaService.resolveMediaPath( "contentbox:sites/logo.png" ) ).toBe( "contentbox:sites/logo.png" );
					}
				);

				it(
					"reads another cbfs disk only when a site uses it for media",
					() => {
						expect( mediaService.resolveMediaPath( "public:logo.png" ) ).toBe( "" );

						withRollback(
							() => {
								var siteService = getInstance( "siteService@contentbox" );
								var site        = siteService.getDefaultSite().setMediaDisk( "public" );
								siteService.save( site );
								ormFlush();

								expect( mediaService.resolveMediaPath( "public:logo.png" ) ).toBe( "public:logo.png" );
								expect( mediaService.resolveMediaPath( "public:../logo.png" ) ).toBe( "" );
								expect( mediaService.resolveMediaPath( "temp:logo.png" ) ).toBe( "" );
							}
						);
					}
				);

				it(
					"rejects anything that could leave the media root",
					() => {
						var paths = [
							"",
							"..",
							"../canary.txt",
							"sites/../../canary.txt",
							"sites/.. /canary.txt",
							"..\canary.txt",
							"sites\..\..\canary.txt",
							"/etc/passwd",
							"C:/windows/win.ini",
							"temp:canary.txt",
							"contentbox:",
							"contentbox:a:b",
							"contentbox:../canary.txt",
							"contentbox:/etc/passwd",
							"logo.png#urlDecode( "%00" )#.txt",
							"logo.png#chr( 10 )#.txt"
						];
						for ( var path in paths ) {
							expect( mediaService.resolveMediaPath( path ) ).toBe( "", "Accepted [#path#]" );
						}
					}
				);

				it(
					"answers 404 to media requests that try to leave the media root",
					() => {
						// Stubbed so a regression fails here instead of streaming the file into the test report
						var provider = prepareMock( mediaService.getDefaultProvider() ).$( "deliverMedia" );

						var paths = [
							"%2e%2e%2fmedia-path-canary.txt",
							"%2e%2e%5cmedia-path-canary.txt",
							"contentbox:..%2fmedia-path-canary.txt",
							"temp:media-path-canary.txt"
						];
						for ( var path in paths ) {
							setup();
							var event = this.get( "__media/#path#" );
							expect( provider.$never( "deliverMedia" ) ).toBeTrue( "Served [#path#]" );
							expect( event.getRenderData().statusCode ).toBe( 404 );
							expect( event.isNoRender() ).toBeFalse( "The 404 is never sent" );
						}
					}
				);
			}
		);
	}

}
