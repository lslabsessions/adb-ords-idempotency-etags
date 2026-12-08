-- Stores user information
-- Each user has one address. The version covers the whole profile
create table lab_users (
    user_id          number generated always as identity primary key,
    display_name     varchar2(100 char) not null,
    street_address   varchar2(200 char) not null,
    postal_code      varchar2(20 char) not null,
    profile_version  number default 1 not null
);

-- Stores the POST requests to the /users endpoint
-- A client can retry the original POST even after the profile changes
create table lab_user_requests (
    client_id        varchar2(128 char) not null,
    idempotency_key  varchar2(128 char) not null,
    request_body     clob not null,
    user_id          number not null references lab_users (user_id),
    primary key (client_id, idempotency_key)
);

select table_name
from user_tables
where table_name in ('LAB_USERS', 'LAB_USER_REQUESTS')
order by table_name;
