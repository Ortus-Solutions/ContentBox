/**
 * What an Editor must not be able to do in the admin
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "Editor permissions", () => {
			beforeEach( () => {
				setup();
				securityService = getInstance( "securityService@contentbox" );
				authorService   = getInstance( "authorService@contentbox" );
				securityService.logout();
				editor = authorService.retrieveUserByUsername( "testermajano" );
				// A pending password reset would redirect every request and hide the result
				wasPasswordReset = editor.getIsPasswordReset();
				editor.setIsPasswordReset( false );
				authorService.save( editor );
				securityService.login( editor, true );
			} );

			afterEach( () => {
				ormClearSession();
				var target = authorService.retrieveUserByUsername( "testermajano" );
				target.setIsPasswordReset( wasPasswordReset );
				authorService.save( target );
				securityService.logout();
			} );

			describe( "secured actions", () => {
				// Adobe cannot call a member function on an array literal
				var targets = [
					"authors.importAll",
					"authors.exportAll",
					"authors.export",
					"authors.doGlobalPasswordReset",
					"permissionGroups.save",
					"permissionGroups.remove",
					"permissionGroups.importAll",
					"tools.doCBPreImport",
					"tools.doCBImport",
					"tools.doDataImport",
					"tools.exporter",
					"tools.doExport",
					"tools.importer",
					"tools.previewExport",
					"tools.doStaticSite",
					"permissionGroups.exportAll",
					"entries.importAll",
					"pages.importAll",
					"pages.exportAll",
					"contentStore.importAll",
					"menus.importAll",
					"categories.exportAll",
					"contentTemplates.importAll"
				];
				targets.each( ( target ) => {
					it( "do not let an Editor reach #target#", () => {
						expect( isBlocked( target ) ).toBeTrue();
					} );
				} );
			} );

			it( "still lets an Administrator import and export", () => {
				var administrator = authorService.retrieveUserByUsername( "lmajano" );
				for ( var target in [ "tools.doCBImport", "authors.importAll", "pages.importAll", "permissionGroups.importAll" ] ) {
					expect( isBlocked( target, administrator ) ).toBeFalse( target );
				}
			} );

			it( "can still change their own profile (control)", () => {
				var originalName = editor.getFirstName();
				submit(
					"/cbadmin/authors/save",
					{
						authorID  : editor.getAuthorID(),
						firstName : "Changed",
						lastName  : editor.getLastName(),
						email     : editor.getEmail(),
						username  : editor.getUsername()
					}
				);
				ormClearSession();
				var changed = authorService.retrieveUserByUsername( "testermajano" );
				var result  = changed.getFirstName();
				changed.setFirstName( originalName );
				authorService.save( changed );

				expect( result ).toBe( "Changed" );
			} );

			it( "does not let an Editor create a permission group", () => {
				var groupService = getInstance( "permissionGroupService@contentbox" );

				submit(
					"/cbadmin/permissionGroups/save",
					{ permissionGroupID : "", name : "spec-escalation", description : "spec" }
				);
				ormClearSession();
				var group = groupService.findByName( "spec-escalation" );
				var found = !isNull( group );
				if ( found ) {
					groupService.delete( group );
				}

				expect( found ).toBeFalse();
			} );

			it( "does not let an Editor import an Administrator", () => {
				var importFile = getTempDirectory() & "spec-admin-#createUUID()#.json";
				fileWrite(
					importFile,
					serializeJSON( [
						{
							"username"  : "spec-escalation",
							"email"     : "spec-escalation@example.com",
							"firstName" : "Spec",
							"lastName"  : "Escalation",
							"password"  : "not-a-real-hash",
							"isActive"         : false,
							"permissions"      : [],
							"permissionGroups" : [],
							"role"      : {
								"role"        : "Administrator",
								"description" : "A ContentBox Administrator",
								"permissions" : []
							}
						}
					] )
				);

				submit( "/cbadmin/authors/importAll", { importFile : importFile } );
				ormClearSession();
				var imported = authorService.findByUsername( "spec-escalation" );
				var role     = isNull( imported ) ? "" : imported.getRole().getRole();
				if ( !isNull( imported ) ) {
					authorService.delete( imported );
				}
				fileDelete( importFile );

				expect( role ).toBeEmpty( "the Editor created a user with the role [#role#]" );
			} );

			describe( "on another user's account", () => {
				beforeEach( () => {
					admin    = authorService.retrieveUserByUsername( "lmajano" );
					original = {
						"firstName"   : admin.getFirstName(),
						"preferences" : admin.getPreferences()
					};
				} );

				afterEach( () => {
					var target = reload();
					target.setFirstName( original.firstName );
					target.setPreferences( original.preferences );
					authorService.save( target );
				} );

				it( "does not let an Editor change the profile", () => {
					submit(
						"/cbadmin/authors/save",
						{
							authorID  : admin.getAuthorID(),
							firstName : "Hijacked",
							lastName  : admin.getLastName(),
							email     : admin.getEmail(),
							username  : admin.getUsername()
						}
					);

					expect( reload().getFirstName() ).toBe( original.firstName );
				} );

				it( "does not let an Editor change the preferences", () => {
					submit(
						"/cbadmin/authors/saveRawPreferences",
						{ authorID : admin.getAuthorID(), preferences : "{""hijacked"":true}" }
					);

					expect( reload().getPreferences() ).notToInclude( "hijacked" );
				} );
			} );
		} );
	}

	private boolean function isBlocked( required string target, author ){
		var event = submit(
			"/cbadmin/#replace( arguments.target, ".", "/" )#",
			{},
			arguments.author ?: editor
		);
		return !event.getPrivateValue( "cbSecurity_validatorResults", { "allow" : true } ).allow;
	}

	private function submit( required route, required struct params, author ){
		var csrf = getInstance( "cbcsrf@cbcsrf" ).generate();
		setup();
		securityService.login( arguments.author ?: editor, true );
		return this.post( route = arguments.route, params = arguments.params.append( { "_csrftoken" : csrf } ) );
	}

	private function reload(){
		ormClearSession();
		return authorService.retrieveUserByUsername( "lmajano" );
	}

}
