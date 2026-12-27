/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * qb PostgreSQL grammar that lowercases every identifier before it is quoted.
 *
 * qb quotes every table and column name it generates, so a migration that creates "FK_siteID" stores that
 * exact mixed-case name. ContentBox queries (Hibernate mappings, entity formulas, plain SQL and HQL) use the
 * same names unquoted, and PostgreSQL folds unquoted names to lowercase, so they look for fk_siteid and fail.
 * Creating everything in lowercase makes both sides agree.
 *
 * TEMPORARY: this is a copy of the grammar proposed to qb (https://github.com/Ortus-Solutions/qb/issues/347).
 * Delete this file, and the PostgreSQL branch in ModuleConfig.autoMigrate(), once qb ships it.
 *
 * The migrations run by the app (CONTENTBOX_AUTO_MIGRATE) use it for PostgreSQL unless DB_GRAMMAR says otherwise.
 * The ContentBox CLI ships the same grammar for the migrations it runs, keep both on the same naming for the life
 * of a database.
 */
component extends="qb.models.Grammars.PostgresGrammar" singleton {

	/**
	 * Lowercase the identifier, then quote it as usual.
	 *
	 * @value The identifier to wrap
	 */
	function wrapValue( required any value ){
		if ( isSimpleValue( arguments.value ) && len( arguments.value ) && arguments.value != "*" ) {
			arguments.value = lCase( toString( arguments.value ) );
		}
		return super.wrapValue( arguments.value );
	}

	/**
	 * Table, column and schema names bound to information_schema lookups (hasTable, hasColumn) must match
	 * the lowercase names this grammar creates.
	 *
	 * @identifier The identifier to look up
	 */
	public string function prepareSchemaIdentifierForLookup( required string identifier ){
		return lCase( arguments.identifier );
	}

}
