/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Tests for the migration helpers in modules/contentbox/migrations/util/MigrationUtils.cfm
 */
component extends="testbox.system.BaseSpec" {
	// Mix the helpers into this spec, the same way the migrations include them
	include "/contentbox/migrations/util/MigrationUtils.cfm";

	/*********************************** BDD SUITES ***********************************/

	function run( testResults, testBox ) {
		describe(
			"Migration Utils",
			() => {
				describe(
					"hasColumn()",
					() => {
						it(
							"finds an existing column",
							() => {
								expect( hasColumn( "cb_setting", "FK_siteID" ) ).toBeTrue();
							}
						);

						it(
							"ignores the case of table and column names",
							() => {
								expect( hasColumn( "cb_setting", "fk_siteid" ) ).toBeTrue();
								expect( hasColumn( "CB_SETTING", "FK_SITEID" ) ).toBeTrue();
								expect( hasColumn( "cb_site", "domainAliases" ) ).toBeTrue();
							}
						);

						it(
							"returns false for a missing column",
							() => {
								expect( hasColumn( "cb_setting", "notAColumn" ) ).toBeFalse();
							}
						);

						it(
							"returns false for a missing table",
							() => {
								expect( hasColumn( "cb_notATable", "FK_siteID" ) ).toBeFalse();
							}
						);
					}
				);

				describe(
					"isColumnNullable()",
					() => {
						it(
							"finds a nullable column, whatever the case of the names",
							() => {
								expect( isColumnNullable( "cb_menuItem", "FK_parentID" ) ).toBeTrue();
								expect( isColumnNullable( "CB_MENUITEM", "fk_parentid" ) ).toBeTrue();
							}
						);

						it(
							"returns false for a NOT NULL column",
							() => {
								expect( isColumnNullable( "cb_menuItem", "title" ) ).toBeFalse();
							}
						);

						it(
							"returns false for a missing column or table",
							() => {
								expect( isColumnNullable( "cb_menuItem", "notAColumn" ) ).toBeFalse();
								expect( isColumnNullable( "cb_notATable", "FK_parentID" ) ).toBeFalse();
							}
						);
					}
				);
			}
		);
	}

}