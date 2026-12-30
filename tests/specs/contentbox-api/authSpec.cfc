component extends="tests.resources.BaseApiTest" {

	/*********************************** LIFE CYCLE Methods ***********************************/
	function beforeAll() {
		super.beforeAll();
	}

	function afterAll() {
		// do your own stuff here
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/
	function run() {
		describe(
			"Authentication Specs",
			() => {
				beforeEach(
					( currentSpec ) => {
						// Setup as a new ColdBox request for this suite, VERY IMPORTANT. ELSE EVERYTHING LOOKS LIKE THE SAME REQUEST.
						setup();
						// Make sure nothing is logged in to start our calls
						securityService.logout();
						jwt.getTokenStorage().clearAll();
					}
				);

				story(
					"I want to authenticate a user via username/password and receive a JWT token",
					() => {
						given(
							"a valid username and password",
							() => {
								then(
									"I will be authenticated and will receive the JWT token",
									() => {
										// Use a user in the seeded db
										var event = this.post(
												"/cbapi/v1/login",
												{
													username: variables.testAdminUsername,
													password: variables.testAdminPassword
												}
											);
										var response = event.getPrivateValue( "Response" );
										expect( response.getError() ).toBeFalse( response.getMessagesString() );
										expect( response.getData() ).toHaveKey( "tokens,author" );
										// debug( response.getData() );
										var decoded = jwt.decode( response.getData().tokens.access_token );
										expect( decoded.sub ).toBe( response.getData().author.authorID );
										expect( decoded.exp ).toBeGTE(
												dateAdd(
													"h",
													1,
													decoded.iat
												)
											);
										var decoded = jwt.decode( response.getData().tokens.refresh_token );
										expect( decoded.sub ).toBe( response.getData().author.authorID );
										expect( response.getData().author.email ).toBe( variables.testAdminEmail );
									}
								);
							}
						);
						given(
							"invalid username and password",
							() => {
								then(
									"I will receive a 401 invalid credentials exception ",
									() => {
										var event = this.post(
												"/cbapi/v1/login",
												{ username: "invalid", password: "invalid" }
											);
										var response = event.getPrivateValue( "Response" );
										expect( response.getError() ).toBeTrue();
										expect( response.getStatusCode() ).toBe( 401 );
									}
								);
							}
						);
					}
				);

				story(
					"API logins must never create an HTML admin session (MFA bypass)",
					() => {
						given(
							"a valid username and password posted to the API login",
							() => {
								then(
									"no HTML session login is persisted",
									() => {
										var cacheStorage = getInstance( "cacheStorage@cbStorages" );
										cacheStorage.clearAll();
										var event = this.post(
												"/cbapi/v1/login",
												{
													username: variables.testAdminUsername,
													password: variables.testAdminPassword
												}
											);
										expect( event.getResponse().getError() ).toBeFalse(
											event.getResponse().getMessagesString()
										);
										expect( cacheStorage.get( "loggedInAuthorID", "" ) ).toBeEmpty();
									}
								);
							}
						);
						given(
							"a request authenticated with a valid JWT",
							() => {
								then(
									"no HTML session login is persisted",
									() => {
										var cacheStorage = getInstance( "cacheStorage@cbStorages" );
										var tokens = jwt.attempt( variables.testAdminUsername,
												variables.testAdminPassword );
										cacheStorage.clearAll();
										var event = GET(
											"/cbapi/v1/whoami",
											{ "x-auth-token": tokens.access_token }
										);
										expect( event.getResponse() ).toHaveStatus( 200 );
										expect( cacheStorage.get( "loggedInAuthorID", "" ) ).toBeEmpty();
									}
								);
							}
						);
						given(
							"SecurityService.login() is called",
							() => {
								then(
									"it persists to the session only when persistSession=true",
									() => {
										var cacheStorage = getInstance( "cacheStorage@cbStorages" );
										var oAuthor = securityService.authenticate(
											username: variables.testAdminUsername,
											password: variables.testAdminPassword
										);
										cacheStorage.clearAll();
										securityService.login( oAuthor );
										expect( cacheStorage.get( "loggedInAuthorID", "" ) ).toBeEmpty();
										securityService.login( oAuthor, true );
										expect( cacheStorage.get( "loggedInAuthorID", "" ) ).toBe( oAuthor.getAuthorID() );
									}
								);
							}
						);
					}
				);

				story(
					"Repeated failed API logins are locked out like admin logins",
					() => {
						beforeEach(
							( currentSpec ) => {
								loginTracker = getInstance( "loginTrackerService@contentbox" );
								loginTracker.truncate();
								allowedFailures = getInstance( "settingService@contentbox" ).getSetting( "cb_security_max_attempts" );
							}
						);
						afterEach(
							( currentSpec ) => {
								loginTracker.truncate();
							}
						);

						var badLogin = ( username ) => {
							// Each attempt is its own request
							setup();
							return this.post( "/cbapi/v1/login", { username: username, password: "wrong" } ).getPrivateValue( "Response" );
						};
						var goodLogin = () => {
							setup();
							return this.post(
								"/cbapi/v1/login",
								{ username: variables.testAdminUsername, password: variables.testAdminPassword }
							).getPrivateValue( "Response" );
						};

						it( "answers 429 after too many failures, even with the right password", () => {
							for ( var i = 1; i <= allowedFailures; i++ ) {
								expect( badLogin( variables.testAdminUsername ).getStatusCode() ).toBe( 401 );
							}
							var response = goodLogin();
							expect( response.getStatusCode() ).toBe( 429 );
							expect( response.getData() ).notToHaveKey( "tokens" );
						} );

						it( "locks out an address that guesses many usernames", () => {
							for ( var i = 1; i <= allowedFailures; i++ ) {
								badLogin( "nobody#i#" );
							}
							expect( goodLogin().getStatusCode() ).toBe( 429 );
						} );

						it( "clears the count after a successful login", () => {
							for ( var i = 1; i < allowedFailures; i++ ) {
								badLogin( variables.testAdminUsername );
							}
							expect( goodLogin().getStatusCode() ).toBe( 200 );
							expect( badLogin( variables.testAdminUsername ).getStatusCode() ).toBe( 401 );
							expect( goodLogin().getStatusCode() ).toBe( 200 );
						} );
					}
				);

				story(
					"I want to be able to logout from the system using my JWT token",
					() => {
						given(
							"a valid incoming jwt token and I issue a logout",
							() => {
								then(
									"my token should become invalidated and I will be logged out",
									() => {
										// Log in
										var token = jwt.attempt( variables.testAdminUsername,
												variables.testAdminPassword );
										var payload = jwt.decode( token.access_token );

										// Now Logout
										var event = post(
											"/cbapi/v1/logout",
											{ "x-auth-token": token.access_token }
										);
										var response = event.getPrivateValue( "Response" );
										expect( response.getError() ).toBeFalse( response.getMessagesString() );
										expect( response.getStatusCode() ).toBe( 200 );
										expect( securityService.isLoggedIn() ).toBeFalse();
									}
								);
							}
						);
						given(
							"an invalid incoming jwt token and I issue a logout",
							() => {
								then(
									"I should see an error message",
									() => {
										// Now Logout
										var event = post( "/cbapi/v1/logout", { "x-auth-token": "123" } );
										var response = event.getPrivateValue( "Response" );
										expect( response.getError() ).toBeTrue( response.getMessagesString() );
										expect( response.getStatusCode() ).toBe( 401 );
									}
								);
							}
						);
					}
				);

				story(
					"I want to be able to know who I am by passing my token",
					() => {
						given(
							"an valid token",
							() => {
								then(
									"I should get my information",
									() => {
										var tokens = jwt.attempt( variables.testAdminUsername,
												variables.testAdminPassword );
										var payload = jwt.decode( tokens.access_token );
										var event = GET(
											"/cbapi/v1/whoami",
											{ "x-auth-token": tokens.access_token }
										);
										expect( event.getResponse() ).toHaveStatus( 200,
												event
													.getResponse()
													.getMemento()
													.toString() );
										expect( event.getResponse().getData().authorID ).toBe( payload.sub );
									}
								);
							}
						);
						given(
							"an invalid token",
							() => {
								then(
									"I should get an error",
									() => {
										// Now Logout
										var event = GET( "/cbapi/v1/whoami", { "x-auth-token": "123" } );
										expect( event.getResponse() ).toHaveStatus( 401,
												event
													.getResponse()
													.getMemento()
													.toString() );
									}
								);
							}
						);
					}
				);

				xstory(
					"I want to send a password reset reminder when I forget my password",
					() => {
						given(
							"an valid email",
							() => {
								then(
									"I should get a reminder sent",
									() => {
										// Now Logout
										var event = POST(
											"/cbapi/v1/forgotPassword",
											{ "email": variables.testAdminUsername }
										);
										expect( event.getResponse() ).toHaveStatus( 200 );
									}
								);
							}
						);
						given(
							"an invalid email",
							() => {
								then(
									"I should get an error",
									() => {
										// Now Logout
										var event = POST(
											"/cbapi/v1/forgotPassword",
											{ "email": "bogus@bogus.com" }
										);
										expect( event.getResponse() ).toHaveStatus( 404 );
									}
								);
							}
						);
					}
				);

				xstory(
					"I want to verify password reset tokens",
					() => {
						given(
							"a valid reset token",
							() => {
								then(
									"I should get a true validation",
									() => {
										var testUser = getInstance( "UserService" ).retrieveUserByUsername( variables.testAdminUsername );
										var token = securityService.generatePasswordResetToken( testUser );
										// Now Logout
										var event = POST( "/cbapi/v1/verifyPasswordReset", { "token": token } );
										expect( event.getResponse() ).toHaveStatus( 200 );
										expect( event.getResponse().getData() ).toBeTrue();
									}
								);
							}
						);
						given(
							"an invalid token",
							() => {
								then(
									"I should get an error",
									() => {
										// Now Logout
										var event = POST(
											"/cbapi/v1/verifyPasswordReset",
											{ "token": "12312312sadfasd4" }
										);
										expect( event.getResponse() ).toHaveStatus( 406 );
										expect( event.getResponse().getData() ).toBeFalse();
									}
								);
							}
						);
					}
				);

				xstory(
					"I want to reset a user password",
					() => {
						beforeEach(
							( currentSpec ) => {
								testResetUser = getInstance( "UserService" ).retrieveUserByUsername( variables.testContractorEmail );
								testResetToken = securityService.generatePasswordResetToken( testResetUser );
							}
						);

						given(
							"a valid reset token and not the previous password",
							() => {
								then(
									"I should reset the password",
									() => {
										// Now Logout
										var event = POST(
											"/cbapi/v1/resetPassword",
											{
												"token"               : testResetToken,
												"password"            : "testing123",
												"passwordConfirmation": "testing123"
											}
										);
										expect( event.getResponse() ).toHaveStatus( 200 );
										expect( event.getResponse().getMessagesString() ).toInclude( "Password reset completed" );
									}
								);
							}
						);
						given(
							"a valid token but incoming passwords don't match",
							() => {
								then(
									"I should get an error",
									() => {
										// Now Logout
										var event = POST(
											"/cbapi/v1/resetPassword",
											{
												"token"               : testResetToken,
												"password"            : "12345678abc$dd",
												"passwordConfirmation": "12344"
											}
										);
										expect( event.getResponse() ).toHaveStatus( 400 );
										expect( event.getResponse().getMessagesString() ).toInclude( "Passwords do not match" );
									}
								);
							}
						);
						given(
							"an invalid token",
							() => {
								then(
									"I should get an error",
									() => {
										// Now Logout
										var event = POST(
											"/cbapi/v1/resetPassword",
											{ "token": "12312312sadfasd4" }
										);
										expect( event.getResponse() ).toHaveStatus( 500 );
									}
								);
							}
						);
					}
				);
			}
		);
	}

}