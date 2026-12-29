/**
 * Values anonymous visitors control must not reach the admin as markup
 */
component extends="tests.resources.BaseTest" {

	variables.PAYLOAD = """><img src=x onerror=alert(1)>";

	function run( testResults, testBox ){
		describe( "Stored XSS in the admin", () => {
			beforeEach( () => {
				setup();
				securityService = getInstance( "securityService@contentbox" );
				commentService  = getInstance( "commentService@contentbox" );
				trackerService  = getInstance( "loginTrackerService@contentbox" );
			} );

			it( "only reports an IP address as the client IP", () => {
				var realIP = securityService.getRealIP();

				expect( reFindNoCase( "^[0-9a-f:.]+$", realIP ) ).toBeTrue( realIP );
				for ( var address in [ "10.1.2.3", "::1", "2001:db8::8a2e:370:7334", "::ffff:192.0.2.1" ] ) {
					expect( securityService.isIPAddress( address ) ).toBeTrue( address );
				}
				for ( var junk in [ PAYLOAD, "", "unknown", "1.2.3.4<script>", "evil.example.com" ] ) {
					expect( securityService.isIPAddress( junk ) ).toBeFalse( junk );
				}
			} );

			it( "encodes a stored comment IP on the moderation screens", () => {
				var comment = commentService.getAll()[ 1 ];
				var oldIP   = comment.getAuthorIP();
				comment.setAuthorIP( PAYLOAD );

				try {
					for ( var view in [ "comments/quickLook", "comments/moderate" ] ) {
						var html = renderAdmin(
							view,
							{ "comment" : comment, "xehCommentRemove" : "" },
							{ "xehCommentstatus" : "" }
						);
						expect( html ).notToInclude( "<img src=x", view );
					}
				} finally {
					comment.setAuthorIP( oldIP );
				}
			} );

			it( "encodes a failed username on the auth logs", () => {
				var entry = trackerService.new( {
					value              : PAYLOAD,
					attempts           : 1,
					createdDate        : now(),
					lastLoginSuccessIP : PAYLOAD
				} );
				var prcValues = {
					"logs"           : [ entry ],
					"lastLogins"     : [ entry ],
					"featureEnabled" : true,
					"xehSettings"    : "",
					"xehTruncate"    : ""
				};

				for ( var view in [ "settings/authLogs", "dashboard/latestLogins" ] ) {
					expect( renderAdmin( view, {}, prcValues ) ).notToInclude( "<img src=x", view );
				}
			} );
		} );
	}

	/**
	 * Render an admin view on its own, without the admin layout and its built assets
	 */
	private string function renderAdmin( required view, struct rcValues = {}, struct prcValues = {} ){
		var event = getRequestContext();
		var prc   = event.getPrivateCollection();

		event.getCollection().append( arguments.rcValues );
		prc.append( arguments.prcValues );
		prc.cbSettings = getInstance( "settingService@contentbox" ).getAllSettings();
		prc.CBHelper   = getInstance( "CBHelper@contentbox" );

		return getInstance( "renderer@coldbox" ).renderView( view = arguments.view, module = "contentbox-admin" );
	}

}
