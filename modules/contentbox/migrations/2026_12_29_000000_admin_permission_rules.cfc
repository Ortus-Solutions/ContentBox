/**
 * The admin actions now declare their permissions, so two firewall rules get wider:
 * content store editors can edit content store items, and cache managers can reload caches.
 * Rules that were customized are left alone.
 */
component {

	function up( schema, qb ) {
		qb.newQuery()
			.from( "cb_securityRule" )
			.where( "securelist", "^contentbox-admin:contentStore\.(editor|remove|save)" )
			.where( "permissions", "CONTENTSTORE_ADMIN" )
			.update( { "securelist" : "^contentbox-admin:contentStore\.remove" } );

		qb.newQuery()
			.from( "cb_securityRule" )
			.where( "securelist", "^contentbox-admin:dashboard\.reload" )
			.where( "permissions", "RELOAD_MODULES" )
			.update( { "permissions" : "RELOAD_MODULES,RELOAD_CACHES" } );
	}

	function down( schema, qb ) {
	}

}
