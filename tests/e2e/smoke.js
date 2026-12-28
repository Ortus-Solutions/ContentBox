// Browser smoke test for a running ContentBox: home page, admin login, dashboard and the authors list.
// It records a video and takes a screenshot of every step. The same file runs against the CLI, Docker, Express and WAR installs.
//
//   BASE=http://127.0.0.1:8589 OUT=./smoke CB_USER=admin CB_PASS=... node smoke.js
//
// Needs `npm i playwright` and `npx playwright install chromium`. Exits 1 on any failed check or JavaScript error.
const { chromium } = require( "playwright" );

const base = ( process.env.BASE || "http://127.0.0.1:8589" ).replace( /\/$/, "" );
const out = process.env.OUT || "smoke-output";
const user = process.env.CB_USER;
const pass = process.env.CB_PASS;
// The first request builds the ORM, it takes a minute on a slow machine
const timeout = Number( process.env.TIMEOUT_MS || 180000 );

if ( !user || !pass ) {
	console.error( "Set CB_USER and CB_PASS" );
	process.exit( 2 );
}

( async () => {
	const failures = [];
	const check = ( name, ok, detail = "" ) => {
		console.log( `${ ok ? "ok  " : "FAIL" } ${ name }${ detail ? " | " + detail : "" }` );
		if ( !ok ) failures.push( name );
	};

	const browser = await chromium.launch();
	let context;
	try {
	context = await browser.newContext( {
		recordVideo : { dir : out + "/video", size : { width : 1280, height : 800 } },
		viewport    : { width : 1280, height : 800 }
	} );
	const page = await context.newPage();
	const errors = [];
	page.on( "pageerror", ( e ) => errors.push( String( e ) ) );
	const shot = ( name ) => page.screenshot( { path : `${ out }/${ name }.png`, fullPage : true } );

	let response = await page.goto( base + "/", { timeout, waitUntil : "load" } );
	check( "home answers 200", response.status() === 200, `${ response.status() } ${ await page.title() }` );
	await shot( "01-home" );

	response = await page.goto( base + "/cbadmin/security/login", { timeout, waitUntil : "load" } );
	check( "login page answers 200", response.status() === 200 );
	await shot( "02-login" );

	await page.fill( "input[name=username]", user );
	await page.fill( "input[name=password]", pass );
	await Promise.all( [
		page.waitForNavigation( { timeout, waitUntil : "load" } ),
		page.click( "button[type=submit], input[type=submit]" )
	] );
	check( "login lands on the dashboard", /cbadmin\/dashboard/.test( page.url() ), page.url() );
	await shot( "03-dashboard" );

	response = await page.goto( base + "/cbadmin/authors", { timeout, waitUntil : "load" } );
	// A signed out visitor is redirected to the login page, which also answers 200
	check( "authors list answers 200", response.status() === 200 && /cbadmin\/authors/.test( page.url() ), page.url() );
	check( "authors list shows the admin", ( await page.content() ).includes( user ) );
	await shot( "04-authors" );

	check( "no JavaScript errors", errors.length === 0, errors.join( " ; " ) );

	} finally {
		// Closing the context flushes the video, also when a step failed
		if ( context ) await context.close().catch( () => {} );
		await browser.close().catch( () => {} );
	}
	process.exit( failures.length ? 1 : 0 );
} )().catch( ( e ) => {
	console.error( "FAIL", e.message );
	process.exit( 1 );
} );
