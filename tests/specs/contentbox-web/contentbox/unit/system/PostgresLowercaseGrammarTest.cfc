/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 */
component extends="tests.resources.BaseTest" {

	function run( testResults, testBox ){
		describe( "PostgreSQL lowercase grammar", () => {
			beforeEach( () => {
				variables.grammar = getInstance( "PostgresLowercaseGrammar@contentbox" );
			} );

			it( "lowercases and quotes a mixed case identifier", () => {
				expect( variables.grammar.wrapValue( "FK_siteID" ) ).toBe( '"fk_siteid"' );
			} );

			it( "lowercases each part of a dotted identifier", () => {
				expect( variables.grammar.wrapValue( "cb_Entry.FK_siteID" ) ).toBe( '"cb_entry"."fk_siteid"' );
			} );

			it( "leaves a star alone", () => {
				expect( variables.grammar.wrapValue( "*" ) ).toBe( "*" );
			} );

			it( "looks up table and column names in lowercase", () => {
				expect( variables.grammar.prepareSchemaIdentifierForLookup( "cb_Entry" ) ).toBe( "cb_entry" );
			} );
		} );
	}

}
