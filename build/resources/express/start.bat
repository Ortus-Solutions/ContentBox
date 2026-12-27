@echo off
rem ContentBox Express for Windows: a self contained ContentBox with its own Java runtime.
rem Start it with start.bat and stop it with Ctrl+C.
rem
rem Settings are environment variables. The defaults run ContentBox on SQLite inside the data folder.
rem   CONTENTBOX_PORT                    the port, default 8589
rem   CONTENTBOX_HOST                    the address to bind, default 127.0.0.1 (use 0.0.0.0 to share it on the network)
rem   CONTENTBOX_ADMIN_USERNAME / _EMAIL / _PASSWORD   the administrator created on the first start
rem   DB_DRIVER, DB_CONNECTIONSTRING, DB_USER, DB_PASSWORD, ORM_DIALECT   to use another database
rem   JAVA_OPTS                          JVM options, default -Xmx1g

setlocal
cd /d "%~dp0"
set "ROOT=%CD%"
set "ROOT_FWD=%ROOT:\=/%"

set "JAVA_HOME=%ROOT%\jre"
set "BOXLANG_HOME=%ROOT%\boxlang"

if not defined DB_DRIVER set "DB_DRIVER=sqlite"
rem DEFAULT_DB is true when this script provides the database, a DB_CONNECTIONSTRING you set is yours
set "DEFAULT_DB=false"
if /i "%DB_DRIVER%"=="sqlite" if not defined DB_CONNECTIONSTRING set "DEFAULT_DB=true"
if /i "%DB_DRIVER%"=="sqlite" (
	if not exist "%ROOT%\data" mkdir "%ROOT%\data"
	set "DB_FILE=%ROOT%\data\contentbox.sqlite"
	if not defined DB_CONNECTIONSTRING set "DB_CONNECTIONSTRING=jdbc:sqlite:%ROOT_FWD%/data/contentbox.sqlite"
	if not defined ORM_DIALECT set "ORM_DIALECT=org.hibernate.community.dialect.SQLiteDialect"
)

rem Build the database on the first start, then keep it up to date
if not defined CONTENTBOX_AUTO_MIGRATE set "CONTENTBOX_AUTO_MIGRATE=true"

rem First start: ask for the administrator, unless the variables are already set
if not defined CONTENTBOX_ADMIN_PASSWORD if "%DEFAULT_DB%"=="true" if not exist "%DB_FILE%" (
	echo Welcome to ContentBox. Let's create the administrator.
	set /p "CONTENTBOX_ADMIN_USERNAME=Username [admin]: "
	if not defined CONTENTBOX_ADMIN_USERNAME set "CONTENTBOX_ADMIN_USERNAME=admin"
	set /p "CONTENTBOX_ADMIN_EMAIL=Email: "
	set /p "CONTENTBOX_ADMIN_PASSWORD=Password (shown as you type): "
)

if not defined JAVA_OPTS set "JAVA_OPTS=-Xmx1g"
if not defined CONTENTBOX_PORT set "CONTENTBOX_PORT=8589"
if not defined CONTENTBOX_HOST set "CONTENTBOX_HOST=127.0.0.1"

echo Starting ContentBox on http://%CONTENTBOX_HOST%:%CONTENTBOX_PORT% (the first start takes a minute while it builds the database)
call "%ROOT%\miniserver\bin\boxlang-miniserver.bat" --port %CONTENTBOX_PORT% --host %CONTENTBOX_HOST% --webroot "%ROOT%\app" --serverHome "%ROOT%\boxlang" --rewrites index.cfm
