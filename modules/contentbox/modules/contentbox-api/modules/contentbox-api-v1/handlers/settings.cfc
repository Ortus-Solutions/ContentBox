/**
 * RESTFul API for Settings
 */
component extends="baseHandler" {
	// DI
	property name="settingService" inject="SettingService@contentbox";

	/**
	 * Display all system settings
	 *
	 * @tags      Settings
	 * @responses contentbox/apidocs/settings/index/responses.json
	 * @x         -contentbox-permissions SYSTEM_RAW_SETTINGS
	 */
	function index( event, rc, prc ) secured="SYSTEM_RAW_SETTINGS" {
		event.getResponse().setData(
				variables
					.settingService
					.getAllSettings()
					.filter(
						function( key, value ) {
							return !variables.settingService.isSecretSetting( arguments.key );
						}
					)
			);
	}

}