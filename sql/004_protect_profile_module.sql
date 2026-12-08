-- Creates an OAuth client
set serveroutput on

declare
    l_client ords_types.t_client_credentials;
begin
    l_client := ords_security.register_client(
        p_name          => 'ords_idempotency_etags_lab_client',
        p_grant_type    => 'client_credentials',
        p_description   => 'Client for the ORDS Idempotency and ETag lab',
        p_support_email => 'lab@example.com'
    );

    l_client := ords_security.rotate_client_secret(
        p_client_key => l_client.client_key
    );

    commit;

    dbms_output.put_line(
        'CLIENT_ID: ' || l_client.client_key.client_id
    );

    dbms_output.put_line(
        'CLIENT_SECRET: ' || l_client.client_secret.secret
    );
end;
/

declare
    c_client_name constant varchar2(255) := 'ords_idempotency_etags_lab_client';
    c_role        constant varchar2(50)  := 'profile_lab_access';
    l_roles       owa.vc_arr;
    l_modules     owa.vc_arr;
    l_patterns    owa.vc_arr;
    l_count       number;
begin
    select count(*) into l_count from user_ords_clients
    where name = c_client_name;
    if l_count = 0 then
        raise_application_error(-20002, 'Select an existing client_credentials client.');
    end if;

    select count(*) into l_count from user_ords_roles where name = c_role;
    if l_count = 0 then
        ords.create_role(p_role_name => c_role);
    end if;

    l_roles(1)   := c_role;
    l_modules(1) := 'profile_lab';
    ords.define_privilege(
        p_privilege_name => 'profile_lab_api',
        p_roles          => l_roles,
        p_patterns       => l_patterns,
        p_modules        => l_modules,
        p_label          => 'Profile lab API'
    );

    select count(*) into l_count from user_ords_client_roles
    where client_name = c_client_name and role_name = c_role;
    if l_count = 0 then
        ords_security.grant_client_role(
            p_client_key => ords_types.oauth_client_key(p_name => c_client_name),
            p_role_name  => c_role
        );
    end if;
    commit;
end;
/

select client_name, role_name
from user_ords_client_roles
where role_name = 'profile_lab_access'
order by client_name;
