/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * qb Oracle grammar that leaves out "ON DELETE NO ACTION" (and RESTRICT) on foreign keys.
 *
 * qb writes `ON DELETE NO ACTION` for any foreign key without an explicit action, and Oracle only accepts
 * `ON DELETE CASCADE` or `ON DELETE SET NULL`, so the first table with a foreign key fails with
 * ORA-02000: missing CASCADE keyword. Leaving the clause out is what NO ACTION means in Oracle.
 *
 * It also runs a multi row insert (INSERT ALL ... SELECT 1 FROM dual) as one INSERT per row. BoxLang adds
 * `RETURNING ROWID INTO ?` to every INSERT on Oracle to read the generated key, which Oracle rejects after
 * `SELECT 1 FROM dual` (ORA-03048, shown as ORA-17009: Closed statement). Every seed of the migrations is one.
 *
 * Finally, qb strips its helper column (QB_RN) from every paged select on Oracle by rebuilding the query with every
 * column typed as varchar when it runs on BoxLang, which fails for any row with a timestamp or a number. This
 * grammar deletes the column from the query instead.
 *
 * ORM columns named like an Oracle keyword (value, key, domain, action, match, module, order, role) are quoted by Hibernate as "value" and "key", in lower case, so
 * this grammar creates and queries them with that exact quoting. Every other identifier stays upper case as qb makes it.
 *
 * TEMPORARY: delete this file, and the Oracle branch in ModuleConfig.resolveMigrationGrammar(), once qb fixes
 * OracleGrammar.indexForeign and BoxLang accepts a multi row insert on Oracle.
 */
component extends="qb.models.Grammars.OracleGrammar" singleton {

	/**
	 * Compile a foreign key without a delete action Oracle does not support.
	 *
	 * @index The foreign key index
	 */
	function indexForeign( required any index ){
		return reReplaceNoCase(
			super.indexForeign( arguments.index ),
			"\s+ON DELETE (NO ACTION|RESTRICT)\s*$",
			""
		);
	}

	/**
	 * Keep the columns Hibernate quotes in lower case, wrap everything else as qb does.
	 *
	 * @value The identifier to wrap
	 */
	function wrapValue( required any value ){
		if ( isSimpleValue( arguments.value ) && listFindNoCase( "value,key,domain,action,match,module,order,role", arguments.value ) ) {
			arguments.value = """#lCase( arguments.value )#""";
		}
		return super.wrapValue( arguments.value );
	}

	/**
	 * Run a multi row insert as one INSERT per row, a paged select without its row number column, and every other
	 * statement as it is.
	 *
	 * @sql The sql string to execute.
	 * @bindings The bindings to apply to the query.
	 * @options Any options to pass to `queryExecute`.
	 */
	public any function runQuery( sql, bindings, options ){
		// A paged select: run it and drop qb's row number column
		if ( findNoCase( "ROWNUM AS ""QB_RN""", arguments.sql ) ) {
			var paged = queryExecute( arguments.sql, arguments.bindings, duplicate( arguments.options ) );
			return queryDeleteColumn( paged, "QB_RN" );
		}
		if ( !reFindNoCase( "^INSERT ALL\s", arguments.sql ) ) {
			return super.runQuery( argumentCollection = arguments );
		}

		var body = reReplaceNoCase( arguments.sql, "^INSERT ALL\s+|\s+SELECT 1 FROM dual\s*$", "", "all" );
		var rows = reMatch( "INTO .*?(?= INTO |$)", body );
		var offset = 1;
		var result = "";
		for ( var row in rows ) {
			var count = len( row ) - len( replace( row, "?", "", "all" ) );
			var rowBindings = count ? arguments.bindings.slice( offset, count ) : [];
			offset += count;
			result = super.runQuery( "INSERT " & row, rowBindings, arguments.options );
		}
		return result;
	}

}
