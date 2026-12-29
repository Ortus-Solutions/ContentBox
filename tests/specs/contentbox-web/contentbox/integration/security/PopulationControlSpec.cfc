/**
 * Entities decide which fields submitted data may fill. Privileged fields are set explicitly.
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "Population control", () => {
			beforeEach( () => {
				setup();
				securityService        = getInstance( "securityService@contentbox" );
				authorService          = getInstance( "authorService@contentbox" );
				roleService            = getInstance( "roleService@contentbox" );
				permissionService      = getInstance( "permissionService@contentbox" );
				permissionGroupService = getInstance( "permissionGroupService@contentbox" );
				settingService         = getInstance( "settingService@contentbox" );
				securityService.logout();
			} );

			afterEach( () => {
				ormClearSession();
				securityService.logout();
			} );

			describe( "entities", () => {
				it( "only let an author's profile fields in", () => {
					var author = populated(
						authorService,
						{
							"firstName"       : "Pop",
							"biography"       : "bio",
							"password"        : "secret",
							"isActive"        : false,
							"is2FactorAuth"   : true,
							"isPasswordReset" : true,
							"role"            : roleService.findByRole( "Administrator" ).getRoleID(),
							"permissions"     : [ anyPermission().getPermissionID() ],
							"isDeleted"       : true
						}
					);

					expect( author.getFirstName() ).toBe( "Pop" );
					expect( author.getBiography() ).toBe( "bio" );
					expect( author.getPassword() ?: "" ).toBe( "" );
					expect( author.getIsActive() ).toBe( authorService.new().getIsActive() );
					expect( author.getIs2FactorAuth() ).toBe( authorService.new().getIs2FactorAuth() );
					expect( author.getIsPasswordReset() ).toBe( authorService.new().getIsPasswordReset() );
					expect( author.hasRole() ).toBeFalse();
					expect( author.getPermissions() ?: [] ).toBeEmpty();
					expect( author.getIsDeleted() ).toBeFalse();
				} );

				it( "do not let a comment approve itself or fake its origin", () => {
					var comment = populated(
						getInstance( "commentService@contentbox" ),
						{
							"content"    : "hello",
							"author"     : "me",
							"isApproved" : true,
							"authorIP"   : "1.1.1.1",
							"isDeleted"  : true
						}
					);

					expect( comment.getContent() ).toBe( "hello" );
					expect( comment.getAuthor() ).toBe( "me" );
					expect( comment.getIsApproved() ).toBeFalse();
					expect( comment.getAuthorIP() ?: "" ).toBe( "" );
					expect( comment.getIsDeleted() ).toBeFalse();
				} );

				it( "protect ids and record flags everywhere", () => {
					var targets = {
						"entryService@contentbox"           : "contentID",
						"pageService@contentbox"            : "contentID",
						"contentStoreService@contentbox"    : "contentID",
						"contentTemplateService@contentbox" : "templateID",
						"categoryService@contentbox"        : "categoryID",
						"menuService@contentbox"            : "menuID",
						"siteService@contentbox"            : "siteID",
						"settingService@contentbox"         : "settingID",
						"securityRuleService@contentbox"    : "ruleID",
						"roleService@contentbox"            : "roleID",
						"permissionService@contentbox"      : "permissionID",
						"permissionGroupService@contentbox" : "permissionGroupID",
						"relocationService@contentbox"      : "relocationID"
					};

					for ( var name in targets ) {
						var entity = populated(
							getInstance( name ),
							{
								"#targets[ name ]#" : "injected",
								"isDeleted"         : true,
								"createdDate"       : "2001-01-01"
							}
						);

						expect( invoke( entity, "get#targets[ name ]#" ) ?: "" ).toBe( "", name );
						expect( entity.getIsDeleted() ).toBeFalse( name );
						expect( year( entity.getCreatedDate() ) ).notToBe( 2001, name );
					}
				} );

				it( "do not let data grant permissions or mark a setting as core", () => {
					var permissionIDs = [ anyPermission().getPermissionID() ];

					var role  = populated( roleService, { "permissions" : permissionIDs } );
					var group = populated( permissionGroupService, { "permissions" : permissionIDs } );

					expect( role.getPermissions() ?: [] ).toBeEmpty();
					expect( group.getPermissions() ?: [] ).toBeEmpty();
					expect( populated( settingService, { "isCore" : true } ).getIsCore() ).toBeFalse();
				} );

				it( "still let trusted code fill protected fields", () => {
					var author = authorService.new(
						properties        = { "password" : "hashed", "isActive" : false },
						ignoreTargetLists = true
					);

					expect( author.getPassword() ).toBe( "hashed" );
					expect( author.getIsActive() ).toBeFalse();
				} );
			} );

			describe( "imports", () => {
				it( "keep an author's password, status, role and permissions", () => {
					var username = "import-#left( createUUID(), 8 )#";
					var hashed   = authorService.retrieveUserByUsername( "lmajano" ).getPassword();

					authorService.importFromData(
						importData = [
							{
								"firstName"        : "Imp",
								"lastName"         : "Orted",
								"username"         : username,
								"email"            : "#username#@example.com",
								"password"         : hashed,
								"isActive"         : false,
								"role"             : { "role" : "Editor" },
								"permissions"      : [ { "permission" : anyPermission().getPermission() } ],
								"permissionGroups" : []
							}
						],
						importLog = createObject( "java", "java.lang.StringBuilder" ).init( "" )
					);
					ormClearSession();
					var imported = authorService.findByUsername( username );

					try {
						expect( imported.getPassword() ).toBe( hashed );
						expect( imported.getIsActive() ).toBeFalse();
						expect( imported.getRole().getRole() ).toBe( "Editor" );
						expect( imported.getPermissions() ).toHaveLength( 1 );
					} finally {
						authorService.delete( imported );
					}
				} );

				it( "keep a role's permissions and a setting's core flag", () => {
					var name = "import-#left( createUUID(), 8 )#";

					roleService.importFromData(
						importData = [
							{
								"role"        : name,
								"description" : "imported",
								"permissions" : [ { "permission" : anyPermission().getPermission() } ]
							}
						],
						importLog = createObject( "java", "java.lang.StringBuilder" ).init( "" )
					);
					settingService.importFromData(
						importData = [ { "name" : name, "value" : "1", "isCore" : true } ],
						importLog  = createObject( "java", "java.lang.StringBuilder" ).init( "" )
					);
					ormClearSession();
					var role    = roleService.findByRole( name );
					var setting = settingService.findWhere( { "name" : name } );

					try {
						expect( role.getPermissions() ).toHaveLength( 1 );
						expect( setting.getIsCore() ).toBeTrue();
					} finally {
						roleService.delete( role );
						settingService.delete( setting );
					}
				} );
			} );

			describe( "admin forms", () => {
				beforeEach( () => {
					editor    = authorService.retrieveUserByUsername( "testermajano" );
					admin     = authorService.retrieveUserByUsername( "lmajano" );
					wasReset  = editor.getIsPasswordReset();
					was2FA    = editor.getIs2FactorAuth();
					biography = editor.getBiography() ?: "";
					editor.setIsPasswordReset( false );
					authorService.save( editor );
				} );

				afterEach( () => {
					ormClearSession();
					var target = authorService.retrieveUserByUsername( "testermajano" );
					target.setIsPasswordReset( wasReset );
					target.setIs2FactorAuth( was2FA );
					target.setBiography( biography );
					authorService.save( target );
				} );

				it( "ignore access fields on an Editor's own profile", () => {
					var marker      = "profile-#createUUID()#";
					var permissions = editor.getPermissions().len();
					expect( permissions ).toBeGT( 0 );

					submit(
						"/cbadmin/authors/save",
						profile( editor ).append( {
							"biography"     : marker,
							"permissions"   : [],
							"is2FactorAuth" : !was2FA,
							"isActive"      : false,
							"password"      : "overwritten",
							"role"          : admin.getRole().getRoleID()
						} ),
						editor
					);
					ormClearSession();
					var saved = authorService.retrieveUserByUsername( "testermajano" );

					expect( saved.getBiography() ).toBe( marker, "the profile was saved" );
					expect( saved.getPermissions() ).toHaveLength( permissions );
					expect( saved.getIs2FactorAuth() ).toBe( was2FA );
					expect( saved.getIsActive() ).toBeTrue();
					expect( saved.getPassword() ).notToBe( "overwritten" );
					expect( saved.getRole().getRole() ).toBe( "Editor" );
				} );

				it( "let a user admin create a user, then change status and role", () => {
					var username = "new-#left( createUUID(), 8 )#";
					var group    = permissionGroupService.new( { "name" : username, "description" : "test" } );
					permissionGroupService.save( group );

					try {
						submit(
							"/cbadmin/authors/doNew",
							{
								"authorID"         : "",
								"firstName"        : "New",
								"lastName"         : "User",
								"username"         : username,
								"email"            : "#username#@example.com",
								"role"             : admin.getRole().getRoleID(),
								"permissionGroups" : group.getPermissionGroupID()
							},
							admin
						);
						ormClearSession();
						var created = authorService.findByUsername( username );

						expect( isNull( created ) ).toBeFalse( "the user was created" );
						expect( created.getRole().getRole() ).toBe( "Administrator" );
						expect( created.getPermissionGroups() ).toHaveLength( 1 );
						expect( created.getPassword() ).notToBe( "" );
						expect( created.getIsPasswordReset() ).toBeTrue();

						submit(
							"/cbadmin/authors/save",
							profile( created ).append( {
								"isActive" : false,
								"role"     : roleService.findByRole( "Editor" ).getRoleID()
							} ),
							authorService.retrieveUserByUsername( "lmajano" )
						);
						ormClearSession();
						var changed = authorService.findByUsername( username );

						expect( changed.getIsActive() ).toBeFalse();
						expect( changed.getRole().getRole() ).toBe( "Editor" );
					} finally {
						ormClearSession();
						var leftover = authorService.findByUsername( username );
						if ( !isNull( leftover ) ) {
							// Deleting a user does not unlink their permission groups yet
							for ( var linked in arraySlice( leftover.getPermissionGroups(), 1 ) ) {
								leftover.removePermissionGroup( linked );
							}
							authorService.delete( leftover );
						}
						permissionGroupService.delete( permissionGroupService.findByName( username ) );
					}
				} );

				it( "still set role and group permissions from their toggles", () => {
					var name       = "toggle-#left( createUUID(), 8 )#";
					var permission = anyPermission().getPermissionID();
					var toggle     = "permissions_#permission#_toggle";

					try {
						submit( "/cbadmin/roles/save", { "roleID" : "", "role" : name, "description" : "t", "#toggle#" : "on" }, admin );
						submit(
							"/cbadmin/permissionGroups/save",
							{ "permissionGroupID" : "", "name" : name, "description" : "t", "#toggle#" : "on" },
							authorService.retrieveUserByUsername( "lmajano" )
						);
						ormClearSession();

						expect( roleService.findByRole( name ).getPermissions() ).toHaveLength( 1 );
						expect( permissionGroupService.findByName( name ).getPermissions() ).toHaveLength( 1 );
					} finally {
						ormClearSession();
						var role  = roleService.findByRole( name );
						var group = permissionGroupService.findByName( name );
						if ( !isNull( role ) ) {
							roleService.delete( role );
						}
						if ( !isNull( group ) ) {
							permissionGroupService.delete( group );
						}
					}
				} );

				it( "still mark a raw setting as core", () => {
					var name = "raw-#left( createUUID(), 8 )#";

					submit( "/cbadmin/settings/saveRaw", { "settingID" : "", "name" : name, "value" : "1", "isCore" : true }, admin );
					ormClearSession();
					var setting = settingService.findWhere( { "name" : name } );

					try {
						expect( isNull( setting ) ).toBeFalse();
						expect( setting.getIsCore() ).toBeTrue();
					} finally {
						if ( !isNull( setting ) ) {
							settingService.delete( setting );
						}
					}
				} );
			} );
		} );
	}

	private function populated( required service, required struct data ){
		var entity = arguments.service.new();
		arguments.service.populate( target = entity, memento = arguments.data );
		return entity;
	}

	private function anyPermission(){
		return permissionService.findByPermission( "AUTHOR_ADMIN" );
	}

	private struct function profile( required author ){
		return {
			"authorID"  : arguments.author.getAuthorID(),
			"firstName" : arguments.author.getFirstName(),
			"lastName"  : arguments.author.getLastName(),
			"email"     : arguments.author.getEmail(),
			"username"  : arguments.author.getUsername()
		};
	}

	private function submit( required route, required struct params, required author ){
		var csrf = getInstance( "cbcsrf@cbcsrf" ).generate();
		setup();
		securityService.login( arguments.author, true );
		return this.post( route = arguments.route, params = arguments.params.append( { "_csrftoken" : csrf } ) );
	}

}
