/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Tests for the migration that lets top level menu items have no parent
 */
component extends="testbox.system.BaseSpec" {

	/*********************************** BDD SUITES ***********************************/

	function run( testResults, testBox ) {
		describe(
			"Menu item parent migration",
			() => {
				beforeEach(
					() => {
						migration = createMock(
							"contentbox.migrations.2026_12_29_120000_menu_item_parent_nullable"
						);
						migration.$( "requireLowercaseGrammarOnPostgreSQL" );
						schema = createStub().$( "alter" );
					}
				);

				it(
					"makes the parent nullable when it is not",
					() => {
						migration.$( "isColumnNullable", false );

						migration.up( schema, {} );

						expect( schema.$callLog().alter ).toHaveLength( 1 );
						var alterCall = schema.$callLog().alter[ 1 ];
						expect( alterCall[ 1 ] ).toBe( "cb_menuItem" );

						// Run the alter callback against a stubbed table
						var column = createStub();
						column.$( "nullable", column );
						var table = createStub().$( "string", column ).$( "modifyColumn" );
						alterCall[ 2 ]( table );

						expect( table.$callLog().string[ 1 ] ).toBe( [ "FK_parentID", 36 ] );
						expect( column.$once( "nullable" ) ).toBeTrue();
						expect( table.$callLog().modifyColumn[ 1 ][ 1 ] ).toBe( "FK_parentID" );
					}
				);

				it(
					"leaves a column that is already nullable alone",
					() => {
						migration.$( "isColumnNullable", true );

						migration.up( schema, {} );

						expect( schema.$never( "alter" ) ).toBeTrue();
					}
				);
			}
		);
	}

}