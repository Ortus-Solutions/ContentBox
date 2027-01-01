/**
 * Base handler for content based API handlers
 */
component extends="baseHandler" {
	// DI
	property name="authorService" inject="authorService@contentbox";

	property name="contentService" inject="ContentService@contentbox";

	property name="categoryService" inject="categoryService@contentbox";

	property name="customFieldService" inject="customFieldService@contentbox";

	property name="HTMLHelper" inject="HTMLHelper@coldbox";
	// The name of the method to use for save persistence on the ORM service
	variables.saveMethod = "save";
	// The name of the method to use for deleting entites on the ORM service
	variables.deleteMethod = "delete";

	/**
	 * Executes before all handler actions
	 *
	 * Callers without full content access (see hasFullContentAccess()) may only operate
	 * against a live (active) site, mirroring SiteService.discoverSite()'s front-end rule.
	 * An inactive site 404s exactly like a non-existent one for them.
	 */
	any function preHandler(
		event,
		rc,
		prc,
		action,
		eventArguments
	) {
		// Verify incoming site
		param rc.site = "";
		prc.oCurrentSite = rc.site = getSiteByIdOrSlugOrFail( rc.site );

		if ( !hasFullContentAccess() && !prc.oCurrentSite.getIsActive() ) {
			throw(
				message      = "No site found for ID/Slug #prc.oCurrentSite.getSlug()#",
				type         = "EntityNotFound",
				extendedinfo = "Site"
			);
		}

		if ( !cbSecure().has( "COMMENTS_ADMIN" ) ) {
			hideComments( rc );
		}

		// Reads by callers who cannot edit this content use the public memento
		if ( listFindNoCase( "index,show", arguments.action ) && !hasFullContentAccess() ) {
			prc.mementoProfile = "public";
			limitIncludes( rc );
		}
	}

	/**
	 * Show a content item using an incoming slug or id
	 *
	 * Callers without full content access (see hasFullContentAccess()) may only resolve
	 * content that is already publicly live on the front-end site: published, not expired,
	 * and not password protected. Everything else 404s exactly like a non-existent id/slug,
	 * so we never confirm the existence of private content to an unprivileged caller.
	 */
	function show( event, rc, prc ) {
		param rc.includes = arrayToList(
			[
				"activeContent",
				"childrenSnapshot:children",
				"customFieldsAsStruct:customFields",
				"linkedContentSnapshot:linkedContent",
				"relatedContentSnapshot:relatedContent",
				"renderedContent"
			]
		);

		if ( !hasFullContentAccess() ) {
			param rc.id = 0;
			var oContent = (
				variables.useGetOrFail ? variables.ormService.getOrFail( rc.id ) : getByIdOrSlugOrFail( rc.id, prc )
			);

			if ( !oContent.isContentPublished() || oContent.isExpired() || oContent.isPasswordProtected() ) {
				throw(
					message      = "No entity found for ID/Slug #rc.id.toString()#",
					type         = "EntityNotFound",
					extendedinfo = variables.entity
				);
			}
		}

		super.show( argumentCollection = arguments );
	}

	/**
	 * True when the current caller (if any) holds admin/editor permission for this content
	 * type, in which case they bypass the public-visibility restrictions applied to
	 * anonymous callers and authenticated callers without that permission alike.
	 *
	 * These actions are whitelisted out of the JWT firewall entirely (see ModuleConfig.cfc),
	 * so the firewall never parses an incoming token for them. We therefore parse it ourselves:
	 * a missing/invalid/expired token throws and is treated as anonymous. jwtAuth().parseToken()
	 * logs the resolved author into cbSecurity's own SecurityService as a side effect, so
	 * cbSecure().has() (an "any of these permissions" check, same as cbSecurity's own
	 * AuthValidator) correctly reflects that authentication afterwards.
	 */
	private boolean function hasFullContentAccess() {
		try {
			jwtAuth().parseToken();
		} catch (any e) {
			return false;
		}
		return cbSecure().has( "#variables.contentType#_ADMIN,#variables.contentType#_EDITOR" );
	}

	/***************************************************************************/
	/** PRIVATE HELPERS **/
	/***************************************************************************/

	/**
	 * Comments carry the commenter's email and IP, so a caller cannot ask for them through content.
	 * The default excludes stay on, and comment properties are dropped from the requested includes.
	 *
	 * @rc The request collection
	 */
	private void function hideComments( required struct rc ) {
		arguments.rc.ignoreDefaults = false;

		if ( !isNull( arguments.rc.includes ) ) {
			var includes = isArray( arguments.rc.includes ) ? arguments.rc.includes : listToArray( arguments.rc.includes );
			arguments.rc.includes = includes
				.filter( ( item ) => !reFindNoCase( "(^|\.)\s*(comments|commentSubscriptions)\s*($|\.|:)", arguments.item ) )
				.toList();
		}
	}

	/**
	 * A public caller may only ask for these extras. Anything else, like `creator` or `creatorEmail`,
	 * would serialize objects and getters that the public profile does not cover.
	 *
	 * @rc The request collection
	 */
	private void function limitIncludes( required struct rc ) {
		arguments.rc.ignoreDefaults = false;

		if ( !isNull( arguments.rc.includes ) ) {
			var allowed = [
				"activeContent",
				"renderedContent",
				"customFields",
				"customFieldsAsStruct:customFields",
				"children",
				"childrenSnapshot:children",
				"linkedContent",
				"linkedContentSnapshot:linkedContent",
				"relatedContent",
				"relatedContentSnapshot:relatedContent"
			];
			var includes = isArray( arguments.rc.includes ) ? arguments.rc.includes : listToArray( arguments.rc.includes );
			arguments.rc.includes = includes
				.filter( ( item ) => allowed.findNoCase( trim( arguments.item ) ) > 0 )
				.toList();
		}
	}

	/**
	 * Shared method for create and update to be DRY
	 *
	 * @populate   Population arguments
	 * @validate   Validation arguments
	 * @saveMethod The method to use for saving entities
	 * @contenType The type used for permission checks
	 */
	private function save(
		event,
		rc,
		prc,
		struct populate    = {},
		struct validate    = {},
		string saveMethod  = variables.saveMethod,
		string contentType = ""
	) {
		// params
		param arguments.populate.composeRelationships = true;
		param rc.includes = arrayToList(
			[
				"activeContent",
				"customFieldsAsStruct:customFields",
				"linkedContentSnapshot:linkedContent",
				"relatedContentSnapshot:relatedContent",
				"renderedContent"
			]
		);
		param rc.excludes = "";
		param rc.ignoreDefaults = false;
		// param content fields
		param rc.id = "";
		param rc.content = "";
		param rc.changelog = len( rc.id ) ? "Update from the ContentBox API" : "Creation from the ContentBox API";

		// Verify content exists ONLY for new objects
		if ( !len( rc.id ) && !len( rc.content ) ) {
			arguments
				.event
				.getResponse()
				.setErrorMessage( "Content is required",
					arguments
						.event
						.STATUS
						.BAD_REQUEST );
			return;
		}
		// Setup Parent if sent!
		if ( !isNull( rc.parent ) && len( rc.parent ) ) {
			rc.parent = getByIdOrSlugOrFail( rc.parent, prc );
		}
		// slugify the incoming title or slug
		if ( !isNull( rc.slug ) && len( rc.slug ) ) {
			rc.slug = variables.HTMLHelper.slugify( listLast( rc.slug, "/" ) );
		}
		// Verify permission for publishing, else save as draft
		if (
			!prc.oCurrentAuthor.hasPermission(
					"#arguments.contentType#_ADMIN,#arguments.contentType#_EDITOR"
				)
		) {
			rc.isPublished = "false";
		}

		// Population arguments
		arguments.populate.memento = rc;
		// Check if creation or editing
		arguments.populate.model = ( !len( rc.id ) ? variables.ormService.new() : getByIdOrSlugOrFail( rc.id, prc ) );
		arguments.populate.nullEmptyInclude = "parent";
		arguments.populate.exclude = "contentID,creator,site,categories,comments,customFields,contentVersions,children,commentSubscriptions";

		// Creator override: Only if you have the right perms
		arguments
			.populate
			.model
			.setCreator( prc.oCurrentAuthor );
		if (
			arguments
							.populate
							.model
							.isLoaded() &&
						!isNull( rc.creator ) &&
					len( rc.creator ) &&
				prc.oCurrentAuthor().hasPermission( "#arguments.contentType#_ADMIN" )
		) {
			arguments
				.populate
				.model
				.setCreator( variables.authorService.retrieveUserById( rc.creator ) );
		}

		// New content belongs to the site of the request
		if ( !arguments.populate.model.isLoaded() ) {
			arguments.populate.model.setSite( prc.oCurrentSite );
		}

		// populate it
		var originalSlug = arguments
			.populate
			.model
			.getSlug();
		arguments.validate.target = this.populate( argumentCollection = arguments.populate );

		// Start save transaction procedures
		transaction {
			// Validate or fail
			prc.oEntity = validateOrFail( argumentCollection = arguments.validate );

			// Do we have any incoming content to create a version for?
			if ( len( rc.content ) ) {
				prc.oEntity.addNewContentVersion(
						content   = rc.content,
						changelog = rc.changelog,
						author    = prc.oCurrentAuthor
					);
			}

			// Inflate Categories if they come as a list of slugs
			if ( !isNull( rc.categories ) ) {
				if ( isSimpleValue( rc.categories ) ) {
					rc.categories = listToArray( rc.categories );
				}
				prc.oEntity.setCategories(
						rc.categories.map(
								function( thisCategory ) {
									return variables.categoryService.getOrCreateBySlug( arguments.thisCategory,
											rc.site );
								}
							)
					);
			}

			// Inflate Custom Fields [ { key : "", value : "" } ] if a string, else this should be an array
			if ( !isNull( rc.customFields ) ) {
				if ( isSimpleValue( rc.customFields ) && isJSON( rc.customFields ) ) {
					rc.customFields = deserializeJSON( rc.customFields );
				}
				prc.oEntity.setCustomFields(
						rc.customFields.map(
								function( thisField ) {
									return variables.customFieldService.new(
											{
												key           : toString( arguments.thisField.key ),
												value         : toString( arguments.thisField.value ),
												relatedContent: prc.oEntity
											}
										);
								}
							)
					);
			}

			// announce it
			announce(
				"#variables
					.settings
					.resources
					.eventPrefix#pre#variables.entity##len( rc.id ) ? "Update" : "Save"#",
				{ entity: prc.oEntity, originalSlug: originalSlug }
			);

			// Save it
			invoke(
				variables.ormService,
				arguments.saveMethod,
				[ prc.oEntity, originalSlug]
			);

			// announce it
			announce(
				"#variables
					.settings
					.resources
					.eventPrefix#post#variables.entity##len( rc.id ) ? "Update" : "Save"#",
				{ entity: prc.oEntity, originalSlug: originalSlug }
			);
		}
		// end transaction

		// Marshall it out
		prc.response.setData(
				prc.oEntity.getMemento(
						includes       = rc.includes,
						excludes       = rc.excludes,
						ignoreDefaults = rc.ignoreDefaults
					)
			);
	}

}