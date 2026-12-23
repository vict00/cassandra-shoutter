CREATE KEYSPACE shoutter
  WITH replication = {'class': 'NetworkTopologyStrategy', 'dc1': 3};

USE shoutter;

CREATE TABLE users (
  username     text PRIMARY KEY,
  display_name text,
  hero_name    text,
  publisher    text,
  created_at   timestamp
);

CREATE TABLE following (
  username text,
  followed text,
  PRIMARY KEY ((username), followed)
);

CREATE TABLE followers (
  username text,
  follower text,
  PRIMARY KEY ((username), follower)
);

CREATE TABLE shouts_by_user (
  username text,
  month    text,
  shout_id timeuuid,
  body     text,
  PRIMARY KEY ((username, month), shout_id)
) WITH CLUSTERING ORDER BY (shout_id DESC);
