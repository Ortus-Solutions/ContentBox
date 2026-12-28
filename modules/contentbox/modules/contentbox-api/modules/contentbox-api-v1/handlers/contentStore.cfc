/**
 * RESTFul CRUD for Content Store items
 *
 * An incoming site identifier is required
 */
component extends="baseContentHandler" {
	// DI
	property name="ormService" inject="ContentStoreService@contentbox";
	// The default sorting order string: permission, name, data desc, etc.
	variables.sortOrder = "publishedDate DESC";
	// The name of the entity this resource handler controls. Singular name please.
	variables.entity = "ContentStore";
	// The permission prefix used to check for full (admin/editor) content access
	variables.contentType = "CONTENTSTORE";
	// Use getOrFail() or getByIdOrSlugOrFail() for show/delete/update actions
	variables.useGetOrFail = false;

	/**
	 * Display all content store items using different filters
	 *
	 * Publicly accessible: only published items are returned, so no authentication is required.
	 *
	 * @tags      ContentStore
	 * @responses contentbox/apidocs/contentStore/index/responses.json
	 * @security  none
	 */
	function index( event, rc, prc ) {
		// Paging + Mementifier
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
		// The parent to filter on, default is root pages
		param rc.parent = "";
		// If passed, this will do a hierarchical search according to this slug prefix. Remember that all hierarchical content's slug field contains its hierarchy: /products/awesome/product1. This prefix will be appended with a `/`
		param rc.slugPrefix = "";
		// If passed, we can do a slug wildcard search
		param rc.slugSearch = "";
		// If passed, it's a slug operation
		param rc.slug = "";

		// If we have a `slug` then we treat it as a /:slug route, due to hierarchical paths
		if (
			rc
					.slug
					.trim()
					.length() >
				0
		) {
			rc.id = rc.slug;
			return show( argumentCollection = arguments );
		}

		// Build up a search criteria and let the base execute it
		arguments.results = variables.ormService.findPublishedContent(
				searchTerm = rc.search,
				category   = rc.category,
				offset     = getPageOffset( rc.page ),
				max        = getMaxRows(),
				sortOrder  = rc.sortOrder,
				siteId     = prc.oCurrentSite.getSiteID(),
				authorID   = rc.author,
				parent     = rc.parent,
				slugPrefix = rc.slugPrefix,
				slugSearch = rc.slugSearch
			);

		// Build to match interface
		arguments.results.records = arguments.results.content;

		// Delegate it!
		super.index( argumentCollection = arguments );
	}

	/**
	 * Show a content store item using the id
	 *
	 * Publicly accessible: anonymous requests only resolve items that are published,
	 * not expired, and not password protected. See baseContentHandler.show().
	 *
	 * @tags      ContentStore
	 * @responses contentbox/apidocs/contentStore/show/responses.json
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
	 * Create a content store item
	 *
	 * @tags        ContentStore
	 * @requestBody contentbox/apidocs/contentStore/create/requestBody.json
	 * @responses   contentbox/apidocs/contentStore/create/responses.json
	 * @x           -contentbox-permissions CONTENTSTORE_ADMIN,CONTENTSTORE_EDITOR
	 */
	function create( event, rc, prc ) secured="CONTENTSTORE_ADMIN,CONTENTSTORE_EDITOR" {
		// Supersize it
		arguments.contentType = variables.contentType;
		super.save( argumentCollection = arguments );
	}

	/**
	 * Update an existing content store item
	 *
	 * @tags      ContentStore
	 * @responses contentbox/apidocs/contentStore/update/responses.json
	 * @x         -contentbox-permissions CONTENTSTORE_ADMIN,CONTENTSTORE_EDITOR
	 */
	function update( event, rc, prc ) secured="CONTENTSTORE_ADMIN,CONTENTSTORE_EDITOR" {
		arguments.contentType = variables.contentType;
		super.save( argumentCollection = arguments );
	}

	/**
	 * Delete a content store item using an id or slug
	 *
	 * @tags      ContentStore
	 * @responses contentbox/apidocs/contentStore/delete/responses.json
	 * @x         -contentbox-permissions CONTENTSTORE_ADMIN
	 */
	function delete( event, rc, prc ) secured="CONTENTSTORE_ADMIN" {
		super.delete( argumentCollection = arguments );
	}

}