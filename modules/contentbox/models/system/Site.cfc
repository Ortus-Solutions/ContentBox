/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * I model a ContentBox site for multi-site support
 */
component
    persistent="true"
    entityname="cbSite"
    table="cb_site"
    extends="contentbox.models.BaseEntity"
    cachename="cbSite"
    cacheuse="read-write"
{

    /**********************************************************************
     * **							DI
     **********************************************************************/

    property name="contentService" inject="provider:contentService@contentbox" persistent="false";

    /**********************************************************************
     * **							PROPERTIES
     **********************************************************************/

    property
        name="siteID"
        column="siteID"
        fieldtype="id"
        generator="uuid"
        length="36"
        ormtype="string"
        update="false";

    property
        name="name"
        column="name"
        ormtype="string"
        notnull="true"
        length="255"
        default="";

    property
        name="slug"
        column="slug"
        ormtype="string"
        notnull="true"
        length="255"
        unique="true"
        default=""
        index="idx_siteSlug";

    property
        name="description"
        column="description"
        ormtype="string"
        notnull="false"
        default=""
        length="500";

    property
        name="keywords"
        column="keywords"
        ormtype="string"
        notnull="false"
        default=""
        length="255";

    property
        name="domain"
        column="domain"
        ormtype="string"
        notnull="false"
        default=""
        length="255";

    property
        name="domainRegex"
        column="domainRegex"
        ormtype="string"
        notnull="false"
        default=""
        length="255";

    property
        name="domainAliases"
        column="domainAliases"
        ormtype="text"
        notnull="false"
        length="8000"
        default="";

    property
        name="tagline"
        column="tagline"
        ormtype="string"
        notnull="false"
        default=""
        length="255";

    property
        name="homepage"
        column="homepage"
        ormtype="string"
        notnull="false"
        default="cbBlog"
        length="255";

    property
        name="isBlogEnabled"
        column="isBlogEnabled"
        ormtype="boolean"
        notnull="true"
        default="true";

    property
        name="isSitemapEnabled"
        column="isSitemapEnabled"
        ormtype="boolean"
        notnull="true"
        default="true";

    property
        name="poweredByHeader"
        column="poweredByHeader"
        ormtype="boolean"
        notnull="true"
        default="true";

    property
        name="adminBar"
        column="adminBar"
        ormtype="boolean"
        notnull="true"
        default="true";

    property
        name="isSSL"
        column="isSSL"
        ormtype="boolean"
        notnull="true"
        default="false";

    property
        name="isActive"
        column="isActive"
        ormtype="boolean"
        notnull="true"
        default="true";

    property
        name="activeTheme"
        column="activeTheme"
        ormtype="string"
        notnull="false"
        default=""
        length="255";

    property
        name="notificationEmails"
        column="notificationEmails"
        ormtype="string"
        notnull="false"
        default=""
        length="500";

    property
        name="notifyOnEntries"
        column="notifyOnEntries"
        ormtype="boolean"
        notnull="true"
        default="true";

    property
        name="notifyOnPages"
        column="notifyOnPages"
        ormtype="boolean"
        notnull="true"
        default="true";

    property
        name="notifyOnContentStore"
        column="notifyOnContentStore"
        ormtype="boolean"
        notnull="true"
        default="true";

    property
        name="mediaDisk"
        column="mediaDisk"
        ormtype="string"
        notnull="false"
        default="contentbox"
        length="50";

    /**********************************************************************
     * **							RELATIONSHIPS
     **********************************************************************/

    // O2M -> Settings
    property
        name="settings"
        singularName="setting"
        fieldtype="one-to-many"
        type="array"
        lazy="true"
        orderby="name"
        cfc="contentbox.models.system.Setting"
        fkcolumn="FK_siteID"
        inverse="true"
        cascade="all-delete-orphan";

    // O2M -> Categories
    property
        name="categories"
        singularName="category"
        fieldtype="one-to-many"
        type="array"
        lazy="true"
        orderby="slug"
        cfc="contentbox.models.content.Category"
        fkcolumn="FK_siteID"
        inverse="true"
        cascade="all-delete-orphan";

    // O2M -> Entries
    property
        name="entries"
        singularName="entry"
        fieldtype="one-to-many"
        type="array"
        lazy="true"
        orderby="createdDate desc"
        cfc="contentbox.models.content.Entry"
        fkcolumn="FK_siteID"
        inverse="true"
        cascade="all-delete-orphan";

    // O2M -> Pages
    property
        name="pages"
        singularName="page"
        fieldtype="one-to-many"
        type="array"
        lazy="true"
        orderby="parent"
        cfc="contentbox.models.content.Page"
        fkcolumn="FK_siteID"
        inverse="true"
        cascade="all-delete-orphan";

    // O2M -> ContentStore
    property
        name="contentStore"
        fieldtype="one-to-many"
        type="array"
        lazy="true"
        orderby="parent"
        cfc="contentbox.models.content.ContentStore"
        fkcolumn="FK_siteID"
        inverse="true"
        cascade="all-delete-orphan";

    // O2M -> menus
    property
        name="menus"
        singularName="menu"
        fieldtype="one-to-many"
        type="array"
        lazy="true"
        orderby="createdDate desc"
        cfc="contentbox.models.menu.Menu"
        fkcolumn="FK_siteID"
        inverse="true"
        cascade="all-delete-orphan";

    /**********************************************************************
     * **							CALUCLATED FIELDS
     **********************************************************************/

    property
        name="numberOfEntries"
        formula="select count(*)
				from cb_entry entry, cb_content content
				where entry.contentID=content.contentID
					and content.FK_siteID = siteID";

    property
        name="numberOfPages"
        formula="select count(*)
				from cb_page page, cb_content content
				where page.contentID=content.contentID
					and content.FK_siteID = siteID";

    property
        name="numberOfContentStore"
        formula="select count(*)
				from cb_contentStore contentStore, cb_content content
				where contentStore.contentID=content.contentID
					and content.FK_siteID = siteID";

    property
        name="numberOfMenus"
        formula="select count(*)
		from cb_menu menu
		where menu.FK_siteID = siteID";

    property
        name="numberOfCategories"
        formula="select count(*)
		from cb_category category
		where category.FK_siteID = siteID";
    /**********************************************************************
     * **							PK + CONSTRAINTS + MEMENTO
     **********************************************************************/

    this.pk = 'siteID';

	/* *********************************************************************
	 **                      POPULATION CONTROL
	 ********************************************************************* */

	// Never filled from submitted data
	this.population = {
		include : [],
		exclude : [
			"siteID",
			"createdDate",
			"modifiedDate",
			"isDeleted",
			"categories",
			"entries",
			"pages",
			"contentStore",
			"menus",
			"numberOfEntries",
			"numberOfPages",
			"numberOfContentStore",
			"numberOfMenus",
			"numberOfCategories"
		]
	};

    this.memento = {
        defaultIncludes: [
            'activeTheme',
            'adminBar',
            'description',
            'domain',
            'domainregex',
            'domainAliases',
            'homepage',
            'isActive',
            'isBlogEnabled',
            'isSitemapEnabled',
            'isSSL',
            'keywords',
            'name',
            'notificationEmails',
            'notifyOnContentStore',
            'notifyOnEntries',
            'notifyOnPages',
            'numberOfCategories',
            'numberOfContentStore',
            'numberOfEntries',
            'numberOfMenus',
            'numberOfPages',
            'poweredByHeader',
            'slug',
            'tagline'
        ],
        defaultExcludes: [
            'categories',
            'contentStore',
            'entries',
            'menus',
            'pages',
            'settings'
        ],
        profiles: {
            export: {
                defaultIncludes: [
                    'categories',
                    'contentStore',
                    'entries',
                    'menus',
                    'pages',
                    'settings'
                ],
                defaultExcludes: ['settings.siteSnapshot', 'menus.siteSnapshot:site']
            }
        }
    };

    this.constraints = {
        'name': {required: true, size: '2..255'},
        'slug': {required: true, size: '2..255', validator: 'UniqueValidator@cborm'},
        'description': {required: false, size: '0..500'},
        'keywords': {required: false, size: '0..255'},
        'domain': {required: true, size: '1..255'},
        'domainRegex': {required: true, size: '1..255'},
        'domainAliases': {required: false, type: 'array'},
        'tagline': {required: false, size: '0..255'},
        'homepage': {required: false, size: '0..255'},
        'isBlogEnabled': {required: true, type: 'boolean'},
        'isSitemapEnabled': {required: true, type: 'boolean'},
        'poweredByHeader': {required: true, type: 'boolean'},
        'adminBar': {required: true, type: 'boolean'},
        'isSSL': {required: true, type: 'boolean'},
        'isActive': {required: true, type: 'boolean'},
        'activeTheme': {required: true, size: '0..255'}
    };

    /**********************************************************************
     * **							PUBLIC METHODS
     **********************************************************************/

    /**
     * Constructor
     */
    function init() {
        variables.settings = [];
        variables.categories = [];
        variables.entries = [];
        variables.pages = [];
        variables.contentStore = [];
        variables.domainAliases = '[]';
        // Some engines (e.g. Adobe ColdFusion) don't apply a property's `default` attribute
        // to a freshly new()'d ORM entity, so set it explicitly here, same as Author.cfc.
        variables.isActive = true;

        super.init();

        // Incorporate all includes to the export profile
        this.memento.profiles.export.defaultIncludes.append(this.memento.defaultIncludes, true);

        return this;
    }

    /**
     * Get the total number of content items in this site
     */
    numeric function getNumberOfContent() {
        return variables.contentService.getTotalContentCount(getsiteID());
    }

    /**
     * I remove all setting associations
     */
    Site function removeAllSettings() {
        if (hasSetting()) {
            variables.settings.clear();
        } else {
            variables.settings = [];
        }
        return this;
    }

    /**
     * I remove all category associations
     */
    Site function removeAllCategories() {
        if (hasCategory()) {
            variables.categories.clear();
        } else {
            variables.categories = [];
        }
        return this;
    }

    /**
     * I remove all entry associations
     */
    Site function removeAllEntries() {
        if (hasEntry()) {
            variables.entries.clear();
        } else {
            variables.entries = [];
        }
        return this;
    }

    /**
     * I remove all menu associations
     */
    Site function removeAllMenus() {
        if (hasMenu()) {
            variables.menus.clear();
        } else {
            variables.menus = [];
        }
        return this;
    }

    /**
     * I remove all page associations
     */
    Site function removeAllPages() {
        if (hasPage()) {
            variables.pages.clear();
        } else {
            variables.pages = [];
        }
        return this;
    }

    /**
     * I remove all contentStore associations
     */
    Site function removeAllContentStore() {
        if (hasContentStore()) {
            variables.contentStore.clear();
        } else {
            variables.contentStore = [];
        }
        return this;
    }

    /**
     * Get the site root URL as defined per the settings
     */
    string function getSiteRoot() {
        var serverPort = getServerPort();
        var domainName = this.getDomain();

        // Return the appropriate site alias Uri from the domain aliases
        // If the domain alias matches the incoming server host name
        if (
            getDomainAliases().some((alias) => alias.keyExists('domainRegex') &&
            reFindNoCase(alias.domainRegex, getServerName()))
        ) {
            domainName = getServerName();
        }

        // Return the appropriate site Uri
        return arrayToList(
            [
                'http',
                (this.getIsSSL() ? 's' : ''),
                '://',
                domainName,
                (listFind('80,443', serverPort) ? '' : ':#serverPort#')
            ],
            ''
        );
    }

    /**
     * A nice snapshot of this entity used for mementifications
     */
    struct function getInfoSnapshot() {
        if (isLoaded()) {
            return {'siteID': getId(), 'slug': getSlug(), 'name': getName()};
        }
        return {};
    }

    /**
     * Tries to get a category object by slug if assigned to this site
     *
     * @return The category object or null if not found
     */
    function getCategory(required slug) {
        if (hasCategory()) {
            var aFound = variables.categories.filter(function(thisCategory) {
                return arguments.thisCategory.getSlug() == slug;
            });
            if (aFound.len()) {
                return aFound[1];
            }
        }
    }

    /**
     * We make sure we only return pages that have no parent to simulate the root hierarchy.
     *
     * @override
     * @root     Show only root level pages if enabled
     */
    function getPages(boolean root = true) {
        if (!arguments.root) {
            return variables.pages;
        }
        return variables.pages.filter(function(thisPage) {
            return !arguments.thisPage.hasParent();
        });
    }

    /**
     * We make sure we only return contentStore that have no parent to simulate the root hierarchy.
     *
     * @override
     * @root     Show only root level contentStore if enabled
     */
    function getContentStore(boolean root = true) {
        if (!arguments.root) {
            return variables.contentStore;
        }
        return variables.contentStore.filter(function(thisContent) {
            return !arguments.thisContent.hasParent();
        });
    }

    /**
     * Get the domain aliases
     *
     * @return The domain aliases as an array
     */
    array function getDomainAliases() {
        return (
            !isNull(variables.domainAliases) && isJSON(variables.domainAliases)
             ? deserializeJSON(variables.domainAliases)
             : []
        );
    }

    /**
     * Get the domain aliases as a string
     *
     * @return The domain aliases as a json string
     */
    string function getDomainAliasesAsJSON() {
        return isNull(variables.domainAliases) ? '[]' : variables.domainAliases;
    }

    /**
     * Set the domain aliases. If the value is an array, it will be serialized to JSON
     * as domain aliases are stored as a JSON string.
     *
     * @aliases The domain aliases as an array or a JSON array string
     */
    Site function setDomainAliases(any aliases = []) {
        variables.domainAliases = isSimpleValue(arguments.aliases)
         ? arguments.aliases
         : serializeJSON(arguments.aliases);
        return this;
    }

    /**
     * Get the server port according to lookup order
     * 1. x-forwarded-port header
     * 2. cgi.server_port
     */
    private function getServerPort() {
        var headers = getHTTPRequestData(false).headers;
        if (structKeyExists(headers, 'x-forwarded-port') && len(headers['x-forwarded-port'])) {
            return headers['x-forwarded-port'];
        }
        return cgi.server_port;
    }

    /**
     * Get the server host according to lookup order
     * 1. x-forwarded-host header
     * 2. cgi.server_host
     */
    private function getServerName() {
        var headers = getHTTPRequestData(false).headers;
        if (structKeyExists(headers, 'x-forwarded-host') && len(headers['x-forwarded-host'])) {
            return headers['x-forwarded-host'];
        }
        return cgi.server_name;
    }

}
