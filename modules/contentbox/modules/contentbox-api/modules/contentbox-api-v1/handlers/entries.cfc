/**
 * RESTFul CRUD for Blog Entries
 *
 * An incoming site identifier is required
 */
component extends="baseContentHandler" {
	// DI
	property name="ormService" inject="EntryService@contentbox";
	// The default sorting order string: permission, name, data desc, etc.
	variables.sortOrder = "publishedDate DESC";
	// The name of the entity this resource handler controls. Singular name please.
	variables.entity = "Entry";
	// The permission prefix used to check for full (admin/editor) content access
	variables.contentType = "ENTRIES";
	// Use getOrFail() or getByIdOrSlugOrFail() for show/delete/update actions
	variables.useGetOrFail = false;

	/**
	 * Display all entries using different filters
	 *
	 * Publicly accessible: only published entries are returned, so no authentication is required.
	 *
	 * @tags      Entries
	 * @responses contentbox/apidocs/entries/index/responses.json
	 * @security  none
	 */
	function index( event, rc, prc ) {
		param rc.page = 1;
		param rc.excludes = "HTMLTitle,HTMLKeywords,HTMLDescription";
		// Criterias and Filters
		param rc.sortOrder = "publishedDate DESC";
		// Search terms
		param rc.search = "";
		// One or a list of categories to filter on
		param rc.category = "";
		// Author ID to filter on
		param rc.author = "";

		// Build up a search criteria and let the base execute it
		arguments.results = variables.ormService.findPublishedContent(
				searchTerm = rc.search,
				category   = rc.category,
				offset     = getPageOffset( rc.page ),
				max        = getMaxRows(),
				sortOrder  = rc.sortOrder,
				siteId     = prc.oCurrentSite.getSiteID(),
				authorID   = rc.author
			);

		// Build to match interface
		arguments.results.records = arguments.results.content;

		// Delegate it!
		super.index( argumentCollection = arguments );
	}

	/**
	 * Show an entry using the id
	 *
	 * Publicly accessible: anonymous requests only resolve entries that are published,
	 * not expired, and not password protected. See baseContentHandler.show().
	 *
	 * @tags      Entries
	 * @responses contentbox/apidocs/entries/show/responses.json
	 * @security  none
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
		param rc.excludes = "";

		super.show( argumentCollection = arguments );
	}

	/**
	 * Create an entry
	 *
	 * @tags        Entries
	 * @requestBody contentbox/apidocs/entries/create/requestBody.json
	 * @responses   contentbox/apidocs/entries/create/responses.json
	 * @x           -contentbox-permissions ENTRIES_ADMIN,ENTRIES_EDITOR
	 */
	function create( event, rc, prc ) secured="ENTRIES_ADMIN,ENTRIES_EDITOR" {
		// Supersize it
		arguments.contentType = variables.contentType;
		super.save( argumentCollection = arguments );
	}

	/**
	 * Update an existing entry
	 *
	 * @tags      Entries
	 * @responses contentbox/apidocs/entries/update/responses.json
	 * @x         -contentbox-permissions ENTRIES_ADMIN,ENTRIES_EDITOR
	 */
	function update( event, rc, prc ) secured="ENTRIES_ADMIN,ENTRIES_EDITOR" {
		// Supersize it
		arguments.contentType = variables.contentType;
		super.save( argumentCollection = arguments );
	}

	/**
	 * Delete an entry using an id or slug
	 *
	 * @tags      Entries
	 * @responses contentbox/apidocs/entries/delete/responses.json
	 * @x         -contentbox-permissions ENTRIES_ADMIN
	 */
	function delete( event, rc, prc ) secured="ENTRIES_ADMIN" {
		super.delete( argumentCollection = arguments );
	}

}