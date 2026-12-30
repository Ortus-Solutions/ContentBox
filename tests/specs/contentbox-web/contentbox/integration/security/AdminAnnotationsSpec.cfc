/**
 * Every admin action declares the permission it needs, the firewall rules are only the coarse gate
 */
component extends="tests.resources.BaseTest" {

	// Permission(s) => the actions that need any one of them
	variables.SECURED = {
		"SITES_ADMIN"        : "sites.index,sites.editor,sites.save,sites.remove",
		"AUTHOR_ADMIN"       : "authors.index,authors.indexTable,authors.permissions,authors.new,authors.doNew,authors.remove,authors.doPasswordReset,authors.savePermission,authors.removePermission,authors.savePermissionGroup,authors.removePermissionGroup,authors.doGlobalPasswordReset,authors.revokeRememberTokens,authors.export,authors.exportAll,authors.importAll",
		"PERMISSIONS_ADMIN"  : "permissionGroups.index,permissionGroups.editor,permissionGroups.save,permissionGroups.remove,permissionGroups.export,permissionGroups.exportAll,permissionGroups.importAll,permissions.index,permissions.save,permissions.remove",
		"ROLES_ADMIN"        : "roles.index,roles.editor,roles.save,roles.remove",
		"SECURITYRULES_ADMIN" : "securityRules.index,securityRules.editor,securityRules.save,securityRules.remove,securityRules.apply,securityRules.changeOrder",
		"PAGES_ADMIN"        : "contentTemplates.index,pages.remove,pages.changeOrder",
		"ENTRIES_ADMIN"      : "entries.remove,entries.changeOrder",
		"CONTENTSTORE_ADMIN" : "contentStore.remove,contentStore.changeOrder",
		"PAGES_ADMIN,PAGES_EDITOR"               : "pages.bulkStatus,pages.clone,pages.editor,pages.save",
		"ENTRIES_ADMIN,ENTRIES_EDITOR"           : "entries.bulkStatus,entries.clone,entries.editor,entries.save",
		"CONTENTSTORE_ADMIN,CONTENTSTORE_EDITOR" : "contentStore.bulkStatus,contentStore.clone,contentStore.editor,contentStore.save",
		"PAGES_ADMIN,PAGES_EDITOR,ENTRIES_ADMIN,ENTRIES_EDITOR,CONTENTSTORE_ADMIN,CONTENTSTORE_EDITOR" : "pages.editorSelector,entries.editorSelector,contentStore.editorSelector",
		"SYSTEM_AUTH_LOGS"          : "dashboard.latestLogins,settings.authLogs,settings.truncateAuthLogs",
		"SYSTEM_RAW_SETTINGS"       : "settings.raw,settings.rawtable,settings.saveRaw,settings.remove,settings.mappingDump,settings.viewCached,settings.flushCache,settings.flushSingletons",
		"SYSTEM_SAVE_CONFIGURATION" : "settings.save,settings.emailTest,settings.revokeRememberTokens",
		"THEME_ADMIN"        : "themes.active,themes.index,themes.saveSettings,themes.activate,themes.rebuildRegistry,themes.remove",
		"GLOBALHTML_ADMIN"   : "globalHTML.index,globalHTML.save",
		"MENUS_ADMIN"        : "menus.index,menus.editor,menus.save,menus.createMenuItem,menus.menuTable,menus.preview,menus.remove",
		"CATEGORIES_ADMIN"   : "categories.index,categories.save,categories.remove",
		"COMMENTS_ADMIN"     : "comments.index,comments.pager,comments.quickLook,comments.settings,comments.doStatusUpdate,comments.editor,comments.moderate,comments.save,comments.saveSettings,comments.remove,comments.removeAllModerated,subscribers.index",
		"EMAIL_TEMPLATE_ADMIN" : "emailTemplates.tester",
		"MEDIAMANAGER_ADMIN" : "ckfilebrowser.index,ckfilebrowser.image,ckfilebrowser.flash,ckfilebrowser.assetChooser,mediamanager.index",
		"WIDGET_ADMIN"       : "widgets.remove",
		"MODULES_ADMIN"      : "modules.index,modules.activate,modules.deactivate,modules.reset,modules.rescan,modules.remove,modules.execute,modules.buildModuleLink",
		"VERSIONS_DELETE"    : "versions.remove",
		"VERSIONS_ROLLBACK"  : "versions.rollback",
		"RELOAD_MODULES,RELOAD_CACHES" : "dashboard.reload",
		"TOOLS_IMPORT"       : "categories.importAll,contentStore.importAll,contentTemplates.importAll,entries.importAll,menus.importAll,pages.importAll,permissions.importAll,roles.importAll,securityRules.importAll,settings.importAll,sites.importAll,tools.importer,tools.doCBPreImport,tools.doCBImport,tools.doDataImport",
		"TOOLS_EXPORT"       : "categories.export,categories.exportAll,contentTemplates.export,contentTemplates.exportAll,menus.export,menus.exportAll,permissions.export,permissions.exportAll,roles.export,roles.exportAll,securityRules.export,securityRules.exportAll,settings.export,settings.exportAll,sites.export,sites.exportAll,tools.exporter,tools.previewExport,tools.doExport,tools.doStaticSite,pages.export,pages.exportAll,entries.export,entries.exportAll,contentStore.export,contentStore.exportAll"
	};

	// Login is enough: dashboard widgets, content helpers, own profile and the login flow
	variables.OPEN = "about.index,authors.myprofile,authors.editor,authors.save,authors.passwordChange,authors.saveSinglePreference,authors.savePreferences,authors.saveRawPreferences,authors.changeEditor,authors.usernameCheck,authors.emailCheck,categories.search,content.preview,content.search,content.slugUnique,content.relatedContentSelector,content.showRelatedContentSelector,content.breakContentLink,content.resetHits,content.latestContentEdits,content.contentByPublishedStatus,contentStore.index,contentStore.contentTable,contentStore.quickLook,contentStore.pager,contentStore.slugify,dashboard.index,dashboard.latestSnapshot,dashboard.latestUserDrafts,dashboard.latestSystemEdits,dashboard.futurePublishedContent,dashboard.expiredContent,dashboard.latestComments,dashboard.latestNews,entries.index,entries.contentTable,entries.quickLook,entries.pager,entries.slugify,menus.filebrowser,menus.slugify,menus.slugUnique,pages.index,pages.contentTable,pages.quickLook,pages.pager,pages.slugify,settings.index,sites.changeSite,versions.index,versions.pager,versions.quickLook,versions.diff,widgets.index,widgets.docs,widgets.editorSelector,widgets.preview,widgets.viewWidgetInstance";

	// The login flow runs before a user is known
	variables.LOGIN_HANDLERS = "security,twofactor,twofactorEnrollment,baseHandler,baseContentHandler";

	function run( testResults, testBox ){
		describe( "Admin annotations", () => {
			beforeEach( () => {
				setup();
				securityService   = getInstance( "securityService@contentbox" );
				authorService     = getInstance( "authorService@contentbox" );
				roleService       = getInstance( "roleService@contentbox" );
				permissionService = getInstance( "permissionService@contentbox" );
				securityService.logout();
			} );

			afterEach( () => {
				ormClearSession();
				securityService.logout();
			} );

			it( "are declared on every admin action", () => {
				var expected = {};
				for ( var permissions in variables.SECURED ) {
					for ( var target in listToArray( variables.SECURED[ permissions ] ) ) {
						expected[ target ] = permissions;
					}
				}
				for ( var target in listToArray( variables.OPEN ) ) {
					expected[ target ] = "";
				}

				var actual   = declaredPermissions();
				var problems = [];
				for ( var target in actual ) {
					if ( !expected.keyExists( target ) ) {
						problems.append( "#target# is not listed" );
					} else if ( actual[ target ] != expected[ target ] ) {
						problems.append( "#target# declares [#actual[ target ]#] not [#expected[ target ]#]" );
					}
				}
				for ( var target in expected ) {
					if ( !actual.keyExists( target ) ) {
						problems.append( "#target# does not exist" );
					}
				}

				expect( problems ).toBeEmpty( problems.toList( "; " ) );
			} );

			it( "are declared on the file browser handlers", () => {
				for ( var handler in [ "Home", "Editor" ] ) {
					var metadata = getComponentMetadata( "contentbox.modules.contentbox-admin.modules.contentbox-filebrowser.handlers.#handler#" );
					var declared = metadata.annotations ?: metadata;
					expect( declared.secured ?: "" ).toBe( "MEDIAMANAGER_ADMIN", handler );
				}
			} );

			it( "require SYSTEM_TAB on the system handlers", () => {
				for ( var handler in [ "settings", "permissions", "roles", "securityRules" ] ) {
					var metadata = getComponentMetadata( "contentbox.modules.contentbox-admin.handlers.#handler#" );
					var declared = metadata.annotations ?: metadata;
					expect( declared.secured ?: "" ).toBe( "SYSTEM_TAB", handler );
				}
			} );

			it( "only use permissions the Administrator holds", () => {
				var administrator = authorService.retrieveUserByUsername( "lmajano" );
				for ( var permissions in variables.SECURED ) {
					for ( var permission in listToArray( permissions ) ) {
						expect( administrator.hasPermission( permission ) ).toBeTrue( permission );
					}
				}
			} );

			describe( "for users", () => {
				it( "need SYSTEM_TAB as well as the action permission", () => {
					var without = userWith( "ROLES_ADMIN" );
					var withTab = userWith( "ROLES_ADMIN,SYSTEM_TAB" );
					expect( isBlocked( "roles.index", without ) ).toBeTrue();
					expect( isBlocked( "roles.index", withTab ) ).toBeFalse();
				} );

				beforeEach( () => {
					created = [];
				} );

				afterEach( () => {
					ormClearSession();
					for ( var name in created ) {
						var user = authorService.findByUsername( name );
						if ( !isNull( user ) ) {
							authorService.delete( user );
						}
						var role = roleService.findByRole( name );
						if ( !isNull( role ) ) {
							role.clearPermissions();
							roleService.delete( role );
						}
					}
				} );

				it( "stop a user who can only log in", () => {
					var name    = userWith( "" );
					var allowed = [];

					for ( var permissions in variables.SECURED ) {
						for ( var target in listToArray( variables.SECURED[ permissions ] ) ) {
							if ( !isBlocked( target, name ) ) {
								allowed.append( target );
							}
						}
					}

					expect( allowed ).toBeEmpty( allowed.toList() );
				} );

				it( "let a content store editor save content store items, but not remove them", () => {
					var name = userWith( "CONTENTSTORE_EDITOR" );

					expect( isBlocked( "contentStore.remove", name ) ).toBeTrue();

					var contentStoreService = getInstance( "contentStoreService@contentbox" );
					submit(
						"/cbadmin/contentStore/save",
						{ "contentID" : "", "title" : name, "slug" : name, "content" : "spec", "description" : "spec", "publishedDate" : dateFormat( now(), "yyyy-mm-dd" ) },
						name
					);
					ormClearSession();
					var saved = contentStoreService.findWhere( { "slug" : name } );
					var found = !isNull( saved );
					if ( found ) {
						contentStoreService.delete( saved );
					}
					expect( found ).toBeTrue( "the content store item was saved" );
				} );

				it( "let a cache manager clear caches but not reload the application", () => {
					var name = userWith( "RELOAD_CACHES" );

					var purge = submit( "/cbadmin/dashboard/reload", { "targetModule" : "cache-purge" }, name );
					expect( getFlashScope().get( "moduleReloaded", "" ) ).toBe( "cache-purge" );

					getFlashScope().clear();
					submit( "/cbadmin/dashboard/reload", { "targetModule" : "orm" }, name );
					expect( getFlashScope().get( "moduleReloaded", "" ) ).toBe( "" );
				} );
			} );
		} );
	}

	/**
	 * Every public action of the admin handlers with the permissions it declares, inherited ones included
	 */
	private struct function declaredPermissions(){
		var results = {};
		var path    = "contentbox.modules.contentbox-admin.handlers";

		for ( var file in directoryList( expandPath( "/contentbox/modules/contentbox-admin/handlers" ), false, "name", "*.cfc" ) ) {
			var handler = listFirst( file, "." );
			if ( listFindNoCase( variables.LOGIN_HANDLERS, handler ) ) {
				continue;
			}
			var metadata = getComponentMetadata( "#path#.#handler#" );
			var seen     = {};
			// Walk up to, but not into, the admin base handler. The child declaration wins
			while ( !isNull( metadata ) && listLast( metadata.name, "." ) != "baseHandler" ) {
				for ( var action in metadata.functions ?: [] ) {
					if (
						( action.access ?: "public" ) == "private" ||
						listFindNoCase( "preHandler,postHandler,aroundHandler,onDIComplete,init", action.name ) ||
						seen.keyExists( action.name )
					) {
						continue;
					}
					seen[ action.name ]                      = true;
					var annotations                          = action.annotations ?: action;
					results[ "#handler#.#action.name#" ]     = annotations.secured ?: "";
				}
				metadata = metadata.extends ?: javacast( "null", "" );
			}
		}
		return results;
	}

	/**
	 * Create a user whose role only logs in, plus the given permissions. Returns the username
	 */
	private string function userWith( required string permissions ){
		var name = "perm-#left( createUUID(), 8 )#";
		var role = roleService.new( { "role" : name, "description" : "spec" } );
		role.setPermissions(
			listToArray( listAppend( "CONTENTBOX_ADMIN", arguments.permissions ) ).map( ( permission ) => {
				return permissionService.findByPermission( arguments.permission );
			} )
		);
		roleService.save( role );

		var user = authorService.new();
		user.setFirstName( "Permission" );
		user.setLastName( "Spec" );
		user.setUsername( name );
		user.setEmail( "#name#@example.com" );
		user.setPassword( authorService.findByUsername( "lmajano" ).getPassword() );
		user.setIsActive( true );
		user.setIsPasswordReset( false );
		user.setRole( role );
		authorService.save( user );
		ormClearSession();

		created.append( name );
		return name;
	}

	private boolean function isBlocked( required string target, required string username ){
		var event = submit( "/cbadmin/#replace( arguments.target, ".", "/" )#", {}, arguments.username );
		return !event.getPrivateValue( "cbSecurity_validatorResults", { "allow" : true } ).allow;
	}

	private function submit( required route, required struct params, required string username ){
		var csrf = getInstance( "cbcsrf@cbcsrf" ).generate();
		setup();
		securityService.login( authorService.retrieveUserByUsername( arguments.username ), true );
		return this.post( route = arguments.route, params = arguments.params.append( { "_csrftoken" : csrf } ) );
	}

	private function getFlashScope(){
		return getRequestContext().getController().getRequestService().getFlashScope();
	}

}
