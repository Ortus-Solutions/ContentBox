/**
 * ContentBox - A Modular Content Platform
 * Copyright since 2012 by Ortus Solutions, Corp
 * www.ortussolutions.com/products/contentbox
 * ---
 * Comment Subsciption service for contentbox
 */
component extends="SubscriptionService" singleton {

	// DI
	property name="contentService" inject="contentService@contentbox";

	function init() {
		super.init(
				entityName      = "cbCommentSubscription",
				useQueryCaching = true
			);
		return this;
	}

	/**
	 * Get grouped subscription data
	 *
	 * @max The max records to return
	 *
	 * @return Array of properties: title, relatedContent, subscriberCount or label, value
	 */
	array function getGroupedSubscriptions( required numeric max = 0 ) {
		if ( !arguments.max ) {
			var sortOrder = "title ASC";
			// Group by the key and the title only. Projecting the whole content entity makes Hibernate select every
			// column of its joined subclass tables (entry, page, content store), and PostgreSQL rejects those in a
			// group by because they are not grouped. The entities are loaded with a second query below.
			var groupProperty = "content.contentID:contentID,content.title:title";
			var countAlias = "subscriberCount";
		} else {
			var sortOrder = "value DESC";
			var groupProperty = "content.title:label";
			var countAlias = "value";
		}

		var results = newCriteria()
			.joinTo( "relatedContent", "content" )
			.withProjections(
				groupProperty = groupProperty,
				count         = "subscriber:#countAlias#"
			)
			.asStruct()
			.list( sortOrder = sortOrder, max = arguments.max );

		if ( !arguments.max && results.len() ) {
			var contentByID = variables.contentService
				.getAll( id = results.map( ( row ) => row.contentID ) )
				.reduce( ( map, content ) => {
					map[ content.getContentID() ] = content;
					return map;
				}, {} );
			results.each( ( row ) => {
				row[ "relatedContent" ] = contentByID[ row.contentID ];
			} );
		}

		return results;
	}

	/**
	 * Get the count of total comment subscriptions
	 */
	public numeric function getGroupedSubscriptionCount() {
		return newCriteria().count();
	}

}