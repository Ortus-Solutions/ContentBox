/**
 * RESTFul CRUD for Content Comments
 *
 * An incoming site identifier is required
 * An incoming contentID or slug is required
 */
component extends="baseHandler" {
	// DI
	property name="ormService" inject="CommentService@contentbox";

	property name="contentService" inject="contentService@contentbox";

	property name="securityService" inject="securityService@contentbox";
	// The default sorting order string: permission, name, data desc, etc.
	variables.sortOrder = "createdDate DESC";
	// The name of the entity this resource handler controls. Singular name please.
	variables.entity = "Comment";
	// Use getOrFail() or getByIdOrSlugOrFail() for show/delete/update actions
	variables.useGetOrFail = true;

	/**
	 * Executes before all handler actions
	 */
	any function preHandler(
		event,
		rc,
		prc,
		action,
		eventArguments
	) {
		// Verify incoming params
		param rc.site = "";
		param rc.contentIdOrSlug = "";

		prc.oCurrentSite = rc.site = getSiteByIdOrSlugOrFail( rc.site );
		prc.contentType = event.getCurrentRouteMeta().contentType;
		prc.oRelatedContent = variables.contentService.getByIdOrSlugOrFail( rc.contentIdOrSlug );
	}

	/**
	 * Display all comments for the requested content object
	 *
	 * @tags      Comments
	 * @responses contentbox/apidocs/comments/index/responses.json
	 */
	function index( event, rc, prc ) {
		param rc.page = 1;
		// Criterias and Filters
		param rc.sortOrder = variables.sortOrder;
		// Approved Bit
		param rc.isApproved = "";

		// Boolean check is approved
		if ( len( rc.isApproved ) && !isBoolean( rc.isApproved ) ) {
			rc.isApproved = "";
		}
		if ( !cbSecure().has( "COMMENTS_ADMIN" ) ) {
			rc.isApproved = true;
			hidePrivateFields( rc );
		}
		// Build up a search criteria and let the base execute it
		arguments.criteria = newCriteria().isEq( "relatedContent.contentID",
				prc.oRelatedContent.getContentID() )// Pin the related content

			// isApproved filter
			.when(
				len( rc.isApproved ),
				function( c ) {
					arguments.c.isEq( "isApproved", javacast( "Boolean", rc.isApproved ) );
				}
			);

		// Delegate it!
		super.index( argumentCollection = arguments );
	}

	/**
	 * Show a comment using an ID
	 *
	 * @tags      Comments
	 * @responses contentbox/apidocs/comments/show/responses.json
	 */
	function show( event, rc, prc ) {
		param rc.includes = "relatedContentSnapshot:relatedContent";
		param rc.excludes = "";

		if ( !cbSecure().has( "COMMENTS_ADMIN" ) ) {
			// A pending comment answers like one that does not exist
			var comment = variables.ormService.getOrFail( rc.id ?: 0 );
			if ( !comment.getIsApproved() ) {
				throw( message = "No entity found for ID #rc.id#", type = "EntityNotFound", extendedinfo = variables.entity );
			}
			hidePrivateFields( rc );
		}

		super.show( argumentCollection = arguments );
	}

	/**
	 * Create a new comment
	 *
	 * @tags        Comments
	 * @requestBody contentbox/apidocs/comments/create/requestBody.json
	 * @responses   contentbox/apidocs/comments/create/responses.json
	 */
	function create( event, rc, prc ) {
		// A new comment belongs to the content in the URL, comes from this client and waits for moderation
		rc.relatedContent                    = prc.oRelatedContent.getContentID();
		rc.authorIP                          = variables.securityService.getRealIP();
		if ( !cbSecure().has( "COMMENTS_ADMIN" ) ) {
			hidePrivateFields( rc );
		}
		arguments.populate.include           = "content,author,authorEmail,authorURL,authorIP,relatedContent";
		arguments.populate.ignoreTargetLists = true;
		super.create( argumentCollection = arguments );
	}

	/**
	 * Update an existing comment
	 *
	 * @tags      Comments
	 * @responses contentbox/apidocs/comments/update/responses.json
	 * @x         -contentbox-permissions COMMENTS_ADMIN
	 */
	function update( event, rc, prc ) secured="COMMENTS_ADMIN" {
		// Comment admins may also approve a comment
		arguments.populate.include           = "content,author,authorEmail,authorURL,isApproved";
		arguments.populate.ignoreTargetLists = true;
		super.update( argumentCollection = arguments );
	}

	/**
	 * Delete a comment
	 *
	 * @tags      Comments
	 * @responses contentbox/apidocs/comments/delete/responses.json
	 * @x         -contentbox-permissions COMMENTS_ADMIN
	 */
	function delete( event, rc, prc ) secured="COMMENTS_ADMIN" {
		super.delete( argumentCollection = arguments );
	}

	/**
	 * Fix the shape of the response, so a caller cannot ask for the commenter's email or IP
	 *
	 * @rc The request collection
	 */
	private void function hidePrivateFields( required struct rc ) {
		arguments.rc.includes       = "relatedContentSnapshot:relatedContent";
		arguments.rc.excludes       = "authorEmail,authorIP";
		arguments.rc.ignoreDefaults = false;
	}

}