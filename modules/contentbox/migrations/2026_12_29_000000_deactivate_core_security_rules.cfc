/**
 * The admin is now guarded in code, so the security rules ContentBox used to ship are deactivated.
 * They are matched by their pattern, including edited ones. Rules you created are left alone.
 */
component {

	// Every pattern ContentBox has ever shipped
	static {
		CORE_PATTERNS = [
			"^contentbox-admin:dashboard\.reload",
			"^contentbox-admin:contentStore\.(editor|remove|save)",
			"^contentbox-admin:contentStore\.remove",
			"^contentbox-admin:modules\..*",
			"^contentbox-admin:mediamanager\..*",
			"^contentbox-admin:versions\.(remove)",
			"^contentbox-admin:versions\.(rollback)",
			"^contentbox-admin:widgets\.(remove|upload|edit|save|create|doCreate)$",
			"^contentbox-admin:tools\.(importer|doImport)",
			"^contentbox-admin:(settings|permissions|roles|securityRules)\..*",
			"^contentbox-admin:settings\.save",
			"^contentbox-admin:settings\.(raw|saveRaw|flushCache|flushSingletons|mappingDump|viewCached|remove)",
			"^contentbox-admin:securityRules\.(remove|save|changeOrder|apply)",
			"^contentbox-admin:roles\.(remove|removePermission|save|savePermission)",
			"^contentbox-admin:permissions\.(remove|save)",
			"^contentbox-admin:pages\.(changeOrder|remove)",
			"^contentbox-admin:themes\.(remove|upload|rebuildRegistry|activate)",
			"^contentbox-admin:entries\.(quickPost|remove)",
			"^contentbox-admin:comments\.(doStatusUpdate|editor|moderate|remove|save|saveSettings)",
			"^contentbox-admin:categories\.(remove|save)",
			"^contentbox-admin:authors\.(remove|removePermission|savePermission|doPasswordReset|new|doNew)",
			"^contentbox-admin:.*",
			"^contentbox-filebrowser:.*",
			"^contentbox-admin:(authors|categories|permissions|roles|settings|pages|entries|contentStore|securityrules)\.importAll$",
			"^contentbox-admin:(authors|categories|permissions|roles|settings|pages|entries|contentStore|securityrules)\.(export|exportAll)$",
			"^contentbox-admin:authors\.(remove|removePermission|savePermission|doPasswordReset)",
			"^contentbox-admin:authors\.(remove|removePermission|savePermission)",
			"^contentbox-admin:emailtemplates\..*",
			"^contentbox-admin:layouts\.(remove|upload|rebuildRegistry|activate)",
			"^contentbox-admin:customHTML\.(editor|remove|save)",
			"^contentbox-admin:(authors|categories|permissions|roles|settings|pages|entries|customHTML|securityrules)\.importAll$",
			"^contentbox-admin:(authors|categories|permissions|roles|settings|pages|entries|customHTML|securityrules)\.(export|exportAll)$",
			"^contentbox-admin:widgets\.(remove|upload|edit|save|create|doCreate)",
			"^contentbox-admin:pages\.(changeOrder|remove|save|editor)",
			"^contentbox-admin:entries\.(quickPost|remove|save|editor)",
			"^contentbox-admin:authors\.(editor|passwordChange|remove|removePermission|save|savePermission)",
			"^contentbox-admin:widgets\.(remove|upload)"
		];
	}

	function up( schema, qb ) {
		// PostgreSQL has a real boolean and refuses a bound number or string for it, SQL Server has no `true`
		var isPostgres = findNoCase( "postgres", getMetadata( qb.getGrammar() ).name );

		qb.newQuery()
			.from( "cb_securityRule" )
			.whereIn( "securelist", static.CORE_PATTERNS )
			.update( { "isDeleted" : qb.raw( isPostgres ? "true" : "1" ) } );
	}

	function down( schema, qb ) {
	}

}
