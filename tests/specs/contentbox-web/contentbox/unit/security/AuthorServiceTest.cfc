/**
 * Author service tests
 */
component extends="tests.resources.BaseTest" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	// executes before all suites+specs in the run() method
	function beforeAll() {
		super.beforeAll();
		setup();
		authorService = getInstance( "authorService@contentbox" );
	}

	/*********************************** BDD SUITES ***********************************/

	function run( testResults, testBox ) {
		// all your suites go here.
		describe(
			"Author Service",
			() => {
				it( "can delete an author who belongs to permission groups", () => {
					var groupService = getInstance( "permissionGroupService@contentbox" );
					var name         = "delete-#left( createUUID(), 8 )#";
					var group        = groupService.new( { "name" : name, "description" : "test" } );
					groupService.save( group );

					var author = authorService.new();
					author.setFirstName( "Delete" );
					author.setLastName( "Me" );
					author.setUsername( name );
					author.setEmail( "#name#@example.com" );
					author.setPassword( authorService.findByUsername( "lmajano" ).getPassword() );
					author.setRole( getInstance( "roleService@contentbox" ).findByRole( "Editor" ) );
					author.addPermissionGroup( group );
					authorService.save( author );
					ormClearSession();

					try {
						authorService.delete( authorService.findByUsername( name ) );
						ormClearSession();

						expect( isNull( authorService.findByUsername( name ) ) ).toBeTrue( "the author is gone" );
						expect( isNull( groupService.findByName( name ) ) ).toBeFalse( "the group stays" );
						expect( groupService.findByName( name ).getAuthors() ).toBeEmpty();
					} finally {
						ormClearSession();
						queryExecute(
							"delete from cb_authorPermissionGroups where FK_permissionGroupID = :id",
							{ "id" : group.getPermissionGroupID() }
						);
						queryExecute( "delete from cb_author where username = :name", { "name" : name } );
						queryExecute( "delete from cb_permissionGroup where name = :name", { "name" : name } );
					}
				} );

				it( "never deletes a shared permission group along with an author", () => {
					var groupService = getInstance( "permissionGroupService@contentbox" );
					var name         = "cascade-#left( createUUID(), 8 )#";
					var group        = groupService.new( { "name" : name, "description" : "test" } );
					groupService.save( group );

					var author = authorService.new();
					author.setFirstName( "Cascade" );
					author.setLastName( "Check" );
					author.setUsername( name );
					author.setEmail( "#name#@example.com" );
					author.setPassword( authorService.findByUsername( "lmajano" ).getPassword() );
					author.setRole( getInstance( "roleService@contentbox" ).findByRole( "Editor" ) );
					author.addPermissionGroup( group );
					authorService.save( author );
					ormClearSession();

					try {
						// Delete the entity alone, skipping the unlinking that AuthorService.delete() does.
						// The database may refuse this: what matters is that the group survives
						try {
							transaction {
								entityDelete( authorService.findByUsername( name ) );
							}
						} catch ( any e ) {
						}
						ormClearSession();

						expect( isNull( groupService.findByName( name ) ) ).toBeFalse( "the group stays" );
					} finally {
						ormClearSession();
						queryExecute(
							"delete from cb_authorPermissionGroups where FK_permissionGroupID = :id",
							{ "id" : group.getPermissionGroupID() }
						);
						queryExecute( "delete from cb_author where username = :name", { "name" : name } );
						queryExecute( "delete from cb_permissionGroup where name = :name", { "name" : name } );
					}
				} );

				it(
					"can search for authors with 2 factor auth status",
					() => {
						var results = authorService.search( twoFactorAuth = "true" );
						for ( var item in results.authors ) {
							expect( item.getIs2FactorAuth() ).toBeTrue();
						}
					}
				);

				it(
					"can search for authors without 2 factor auth status",
					() => {
						var results = authorService.search( twoFactorAuth = "false" );
						for ( var item in results.authors ) {
							expect( item.getIs2FactorAuth() ).toBeFalse();
						}
					}
				);

				it(
					"can be created",
					() => {
						expect( isObject( authorService ) ).toBeTrue();
					}
				);

				it(
					"can get status author reports",
					() => {
						var report = authorService.getStatusReport();
						expect( report )
							.toHaveKey( "active" )
							.toHaveKey( "deactivated" )
							.toHaveKey( "2FactorAuthEnabled" )
							.toHaveKey( "2FactorAuthDisabled" );
					}
				);

				it(
					"can check for non existent usernames",
					() => {
						var results = authorService.usernameFound( "bogus" );
						expect( results ).toBeFalse();
					}
				);

				it(
					"can check for existent usernames",
					() => {
						var results = authorService.usernameFound( "lmajano" );
						expect( results ).toBeTrue();
					}
				);

				it(
					"can check for non existent emails",
					() => {
						var results = authorService.emailFound( "bogus" );
						expect( results ).toBeFalse();
					}
				);

				it(
					"can check for existent emails",
					() => {
						var results = authorService.emailFound( "lmajano@gmail.com" );
						expect( results ).toBeTrue();
					}
				);
			}
		);
	}

}