ContentBox Express
==================

A self contained ContentBox: a BoxLang MiniServer, a Java 21 runtime (Liberica JDK Lite) and ContentBox
with its dependencies. Nothing else needs to be installed.

Start
-----
  Linux and macOS:  ./start.sh
  Windows:          start.bat

The first start asks for the administrator username, email and password, builds a SQLite database in the
data folder and then serves ContentBox on http://127.0.0.1:8589 . The first page takes about a minute.
Open http://127.0.0.1:8589/cbadmin to log in.

Settings
--------
Settings are environment variables, see the top of the start script. The most useful:

  CONTENTBOX_PORT, CONTENTBOX_HOST     where to listen
  CONTENTBOX_ADMIN_USERNAME, CONTENTBOX_ADMIN_EMAIL, CONTENTBOX_ADMIN_PASSWORD
                                       create the administrator without being asked (for scripts)
  DB_DRIVER, DB_CONNECTIONSTRING, DB_USER, DB_PASSWORD, ORM_DIALECT
                                       use MySQL, PostgreSQL, SQL Server or Oracle instead of SQLite

Move it
-------
Everything lives in this folder. Your database is data/contentbox.sqlite and your uploads are in
app/modules_app/contentbox-custom/_content . Copy the folder to a USB drive or another machine of the same
operating system and processor type and start it there.

Documentation: https://contentbox.ortusbooks.com
