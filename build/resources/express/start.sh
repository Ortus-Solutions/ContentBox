#!/bin/sh
# ContentBox Express for Linux and macOS: a self contained ContentBox with its own Java runtime.
# Start it with ./start.sh and stop it with Ctrl+C.
#
# Settings are environment variables. The defaults run ContentBox on SQLite inside the data folder.
#   CONTENTBOX_PORT                    the port, default 8589
#   CONTENTBOX_HOST                    the address to bind, default 127.0.0.1 (use 0.0.0.0 to share it on the network)
#   CONTENTBOX_ADMIN_USERNAME / _EMAIL / _PASSWORD   the administrator created on the first start
#   DB_DRIVER, DB_CONNECTIONSTRING, DB_USER, DB_PASSWORD, ORM_DIALECT   to use another database
#   JAVA_OPTS                          JVM options, default -Xmx1g

cd "$(dirname "$0")" || exit 1
ROOT="$(pwd)"

export JAVA_HOME="$ROOT/jre"
export BOXLANG_HOME="$ROOT/boxlang"
chmod +x "$ROOT/jre/bin/"* "$ROOT/miniserver/bin/boxlang-miniserver" 2>/dev/null

: "${DB_DRIVER:=sqlite}"
# DEFAULT_DB is true when this script provides the database, a DB_CONNECTIONSTRING you set is yours
DEFAULT_DB=false
if [ "$DB_DRIVER" = "sqlite" ] && [ -z "$DB_CONNECTIONSTRING" ]; then
	DEFAULT_DB=true
fi
if [ "$DB_DRIVER" = "sqlite" ]; then
	mkdir -p "$ROOT/data"
	DB_FILE="$ROOT/data/contentbox.sqlite"
	: "${DB_CONNECTIONSTRING:=jdbc:sqlite:$DB_FILE}"
	: "${ORM_DIALECT:=org.hibernate.community.dialect.SQLiteDialect}"
	export ORM_DIALECT
fi
export DB_DRIVER DB_CONNECTIONSTRING

# Build the database on the first start, then keep it up to date
: "${CONTENTBOX_AUTO_MIGRATE:=true}"
export CONTENTBOX_AUTO_MIGRATE

# First start: ask for the administrator, unless the variables are already set
if [ -z "$CONTENTBOX_ADMIN_PASSWORD" ] && [ "$DEFAULT_DB" = "true" ] && [ ! -f "$DB_FILE" ]; then
	if [ ! -t 0 ]; then
		echo "First start: set CONTENTBOX_ADMIN_USERNAME, CONTENTBOX_ADMIN_EMAIL and CONTENTBOX_ADMIN_PASSWORD, then run ./start.sh again."
		exit 1
	fi
	echo "Welcome to ContentBox. Let's create the administrator."
	printf "Username [admin]: "; read -r CONTENTBOX_ADMIN_USERNAME
	printf "Email: "; read -r CONTENTBOX_ADMIN_EMAIL
	printf "Password: "; stty -echo 2>/dev/null; read -r CONTENTBOX_ADMIN_PASSWORD; stty echo 2>/dev/null; echo
	CONTENTBOX_ADMIN_USERNAME="${CONTENTBOX_ADMIN_USERNAME:-admin}"
	export CONTENTBOX_ADMIN_USERNAME CONTENTBOX_ADMIN_EMAIL CONTENTBOX_ADMIN_PASSWORD
fi

: "${JAVA_OPTS:=-Xmx1g}"
export JAVA_OPTS
PORT="${CONTENTBOX_PORT:-8589}"
HOST="${CONTENTBOX_HOST:-127.0.0.1}"

echo "Starting ContentBox on http://$HOST:$PORT (the first start takes a minute while it builds the database)"
exec "$ROOT/miniserver/bin/boxlang-miniserver" \
	--port "$PORT" --host "$HOST" \
	--webroot "$ROOT/app" --serverHome "$ROOT/boxlang" \
	--rewrites index.cfm
