/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 */
component extends="tests.resources.BaseTest" {

	/*********************************** BDD SUITES ***********************************/

	function run( testResults, testBox ) {
		describe(
			"Settings Services",
			() => {
				beforeEach(
					( currentSpec ) => {
						model = prepareMock( getInstance( "SettingService@contentbox" ) );
						cache = model.getSettingsCacheProvider();
					}
				);

				it(
					"can flush settings",
					() => {
						model.storeSettings( { global: {}, sites: {} } );
						expect( model.getAllSettings() ).toBeEmpty();
						model.flushSettingsCache();
						expect( model.getAllSettings() ).notToBeEmpty();
					}
				);

				it(
					"does not cache or log the provisioning variables of a new install as settings",
					() => {
						var env = {
							"CONTENTBOX_ADMIN_USERNAME" : "boss",
							"CONTENTBOX_ADMIN_PASSWORD" : "Env-Secret-Value-1",
							"CONTENTBOX_MAIL_PASSWORD"  : "Mail-Secret-Value-1",
							"CONTENTBOX_SITE_NAME"      : "My Site",
							"CONTENTBOX_AUTO_MIGRATE"   : "true",
							"CONTENTBOX_PORT"           : "8589",
							"CONTENTBOX_cb_test_flag"   : "on"
						};
						var logged = [];
						var logStub = createStub().$( "info" ).$callback( ( message, extra = {} ) => {
							logged.append( serializeJSON( arguments ) );
						} );
						model.$property( propertyName = "oSystem", propertyScope = "variables", mock = createStub().$( "getEnv", env ) );
						model.$property( propertyName = "log", propertyScope = "variables", mock = logStub );

						try {
							model.loadEnvironmentOverrides();
							var global = model.getSettingsContainer().global;
							// a real override is kept
							expect( global ).toHaveKey( "cb_test_flag" );
							// the provisioning variables are not settings
							expect( global ).notToHaveKey( "ADMIN_PASSWORD" );
							expect( global ).notToHaveKey( "ADMIN_USERNAME" );
							expect( global ).notToHaveKey( "MAIL_PASSWORD" );
							expect( global ).notToHaveKey( "SITE_NAME" );
							expect( global ).notToHaveKey( "AUTO_MIGRATE" );
							expect( global ).notToHaveKey( "PORT" );
							// and no secret reached the log
							var everything = logged.toList( " " );
							expect( everything ).notToInclude( "Env-Secret-Value-1" );
							expect( everything ).notToInclude( "Mail-Secret-Value-1" );
						} finally {
							model.flushSettingsCache();
						}
					}
				);

				it(
					"can get all settings",
					() => {
						var r = model.getAllSettings();
						expect( r ).toBeStruct().notToBeEmpty();
					}
				);
			}
		);
	}

}