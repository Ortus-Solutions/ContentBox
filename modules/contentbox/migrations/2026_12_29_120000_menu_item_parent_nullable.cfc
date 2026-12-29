/**
 * Top level menu items have no parent, so cb_menuItem.FK_parentID must accept NULL.
 *
 * The install migration creates the column nullable since CONTENTBOX-1529 (2024-11-01). Databases created before
 * that still have it as NOT NULL and cannot save a menu with items. This migration fixes them.
 */
component {
	// Include Utils
	include template="./util/MigrationUtils.cfm";

	function up( schema, qb ) {
		requireLowercaseGrammarOnPostgreSQL( arguments.schema );

		// New installs already have it. This also covers SQLite, where columns cannot be modified
		if ( isColumnNullable( "cb_menuItem", "FK_parentID" ) ) {
			return;
		}

		arguments.schema.alter(
			"cb_menuItem",
			( table ) => {
				table.modifyColumn( "FK_parentID", table.string( "FK_parentID", 36 ).nullable() );
			}
		);
	}

	/**
	 * No revert: top level menu items would violate the old constraint.
	 */
	function down( schema, qb ) {

	}

}